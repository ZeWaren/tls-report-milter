use std::error::Error;
use std::ffi::OsStr;
use std::io::{Cursor, Read};
use std::path::Path;
use std::sync::LazyLock;
use flate2::read::GzDecoder;
use mail_parser::{Message, MessageParser, MimeHeaders};
use regex::Regex;

/// Upper bound on the size of a decompressed attachment: the attachment is chosen by the sender,
/// so a few hundred bytes of gzip could otherwise expand into gigabytes of text.
const MAX_REPORT_BYTES: u64 = 8 * 1024 * 1024;

/// The reports found in an email, and the problems met while reading it. A problem with one
/// attachment doesn't stop the other attachments from being read.
pub struct EmailExtraction {
    pub reports: Vec<String>,
    pub problems: Vec<String>,
}

/// Read an email body and extract its TLSRPT reports as a vector of strings
pub fn extract_reports_from_email(email_body: String) -> Result<EmailExtraction, Box<dyn Error>> {
    // Parse the email:
    let message = MessageParser::default()
        .parse(email_body.as_str())
        .ok_or("could not parse the email")?;

    // Extract the attachments from the email:
    let mut attachments = Vec::new();
    extract_attachments(&message, &mut attachments);

    // Loop over all the attachments:
    let mut extraction = EmailExtraction {
        reports: Vec::new(),
        problems: Vec::new(),
    };
    for (filename, attachment) in attachments {

        // Extract the extension of the file:
        let path = Path::new(&filename);
        let extension = path.extension().and_then(OsStr::to_str);

        // Decompress the file:
        match extension {
            Some("gz") => {
                match decompress_report(attachment) {
                    Ok(report) => extraction.reports.push(report),
                    Err(error) => extraction.problems.push(format!(
                        "Could not decompress the attachment \"{filename}\": {error}"
                    )),
                }
            }
            Some("json") => {
                match std::str::from_utf8(attachment) {
                    Ok(report) => extraction.reports.push(report.to_string()),
                    Err(error) => {
                        extraction.problems.push(format!("Could not read the attachment \"{filename}\": {error}"))
                    }
                }
            }
            _ => {}
        }
    }

    Ok(extraction)
}

/// Decompress a gzip attachment, refusing to expand it past `MAX_REPORT_BYTES`
fn decompress_report(attachment: &[u8]) -> Result<String, Box<dyn Error>> {
    let mut decoder = GzDecoder::new(Cursor::new(attachment));

    // Read one byte more than allowed, so that an oversized report can be told apart from a report
    // that fits exactly:
    let mut decompressed = Vec::new();
    decoder.by_ref().take(MAX_REPORT_BYTES + 1).read_to_end(&mut decompressed)?;
    if decompressed.len() as u64 > MAX_REPORT_BYTES {
        return Err(format!("the decompressed attachment is bigger than {MAX_REPORT_BYTES} bytes").into());
    }

    Ok(String::from_utf8(decompressed)?)
}

/// Extract the TLSRPT attachments from an email
fn extract_attachments<'a>(message: &'a Message<'a>, attachments: &mut Vec<(String, &'a [u8])>) {
    // Check the format of TLSRPT report attachments, as defined by the ABNF in RFC 8460 section 5.1:
    //     filename = sender "!" policy-domain "!" begin-timestamp "!" end-timestamp
    //                [ "!" unique-id ] "." extension
    //     extension = "json" / "json.gz"
    // Example: google.com!example.net!1795564800!1795651199!001.json.gz
    static REPORT_FILENAME: LazyLock<Regex> =
        LazyLock::new(|| Regex::new(r"^[^!]+![^!]+!\d+!\d+(![A-Za-z0-9]+)?\.(json|json\.gz)$").unwrap());

    for attachment in message.attachments() {
        if !attachment.is_message() {
            let filename = attachment.attachment_name().unwrap_or("Untitled").to_string();
            if !REPORT_FILENAME.is_match(filename.as_str()) {
                // The filename doesn't match our expect format, let's ignore it:
                continue;
            }
            attachments.push((filename, attachment.contents()));
        } else {
            // This part of the message is a group of message, let's recurse:
            extract_attachments(attachment.message().unwrap(), attachments);
        }
    }
}

#[cfg(test)]
mod tests {
    use std::error::Error;
    use std::fs;
    use flate2::write::GzEncoder;
    use flate2::Compression;
    use std::io::Write;
    use crate::tlsrpt_email_parser::{decompress_report, extract_reports_from_email, MAX_REPORT_BYTES};
    use crate::tlsrpt_report_model::{PolicyTypeEnum, TlsrptReport};
    use crate::tlsrpt_report_process::check_tlsrpt_report;
    use serde_json::from_str;

    #[test]
    fn it_parse_email_with_gzip() -> Result<(), Box<dyn Error>> {
        let reference_report: String = fs::read_to_string("tests/tlsrpt_reports/passing_tlsrpt_report.json")?;
        let extraction =
            extract_reports_from_email(fs::read_to_string("tests/tlsrpt_emails/real-report-1.eml").unwrap())?;
        assert_eq!(extraction.reports.len(), 1);
        assert_eq!(extraction.reports[0], reference_report);
        Ok(())
    }

    #[test]
    fn it_parse_email_with_plain_json() -> Result<(), Box<dyn Error>> {
        let reference_report: String = fs::read_to_string("tests/tlsrpt_reports/passing_tlsrpt_report.json")?;
        let extraction =
            extract_reports_from_email(fs::read_to_string("tests/tlsrpt_emails/report-with-json.eml").unwrap())?;
        assert_eq!(extraction.reports.len(), 1);
        assert_eq!(extraction.reports[0], reference_report);
        Ok(())
    }

    #[test]
    fn it_parse_unrelated_email() -> Result<(), Box<dyn Error>> {
        let extraction =
            extract_reports_from_email(fs::read_to_string("tests/tlsrpt_emails/not-a-tlsrpt-report.eml").unwrap())?;
        assert_eq!(extraction.reports.len(), 0);
        assert_eq!(extraction.problems.len(), 0);
        Ok(())
    }

    #[test]
    fn it_parse_email_with_unreadable_gzip() -> Result<(), Box<dyn Error>> {
        // This email has a gzip attachment that cannot be read: it is reported as a problem, but
        // reading the email as a whole doesn't fail:
        let extraction =
            extract_reports_from_email(fs::read_to_string("tests/tlsrpt_emails/report-with-unreadable-gz.eml").unwrap())?;
        assert!(extraction.reports.is_empty());
        assert_eq!(extraction.problems.len(), 1);
        Ok(())
    }

    #[test]
    fn it_keeps_reading_the_other_attachments_of_an_email() -> Result<(), Box<dyn Error>> {
        // The first attachment is a broken gzip file, the second one is a valid report: the broken
        // one must not hide the valid one, otherwise a corrupt attachment would hide a report:
        let extraction =
            extract_reports_from_email(fs::read_to_string("tests/tlsrpt_emails/broken-and-good-attachment.eml").unwrap()).unwrap();
        assert_eq!(extraction.reports.len(), 1);
        assert_eq!(extraction.problems.len(), 1);
        Ok(())
    }

    #[test]
    fn it_ignore_attachments_with_the_wrong_filename() -> Result<(), Box<dyn Error>> {
        // The attachment is a valid gzip file, but its filename doesn't match the ABNF of RFC 8460:
        let extraction = extract_reports_from_email(
            fs::read_to_string("tests/tlsrpt_emails/report-with-unexpected-filename.eml").unwrap(),
        )?;
        assert_eq!(extraction.reports.len(), 0);
        Ok(())
    }

    #[test]
    fn it_reads_a_report_whose_policy_type_is_unknown_to_us() -> Result<(), Box<dyn Error>> {
        // Senders register new policy types over time: an unknown one must not stop the report
        // from being read:
        let extraction = extract_reports_from_email(
            fs::read_to_string("tests/tlsrpt_emails/report-with-unknown-policy-type.eml").unwrap(),
        )?;
        assert_eq!(extraction.reports.len(), 1);

        let document: TlsrptReport = from_str(extraction.reports[0].as_str())?;
        assert_eq!(document.policies.len(), 1);
        assert!(matches!(document.policies[0].policy.policy_type, PolicyTypeEnum::Other));
        for policy in &document.policies {
            assert!(check_tlsrpt_report(&document, policy).result);
        }
        Ok(())
    }

    #[test]
    fn it_extract_the_reports_of_every_email_we_received() -> Result<(), Box<dyn Error>> {
        // Real emails, all of them success-only reports, so all of them must be discarded:
        for number in 1..=6 {
            let path = format!("tests/tlsrpt_emails/real-report-{}.eml", number);
            let extraction = extract_reports_from_email(fs::read_to_string(&path).unwrap())?;
            assert_eq!(extraction.reports.len(), 1, "{}", path);

            let document: TlsrptReport = from_str(extraction.reports[0].as_str())?;
            assert_eq!(document.policies.len(), 1, "{}", path);
            for policy in &document.policies {
                assert!(check_tlsrpt_report(&document, policy).result, "{}", path);
            }
        }
        Ok(())
    }

    #[test]
    fn it_refuses_a_gzip_bomb() -> Result<(), Box<dyn Error>> {
        // A few kilobytes of gzip that expand way past the allowed size:
        let mut encoder = GzEncoder::new(Vec::new(), Compression::default());
        for _ in 0..=MAX_REPORT_BYTES / 1024 {
            encoder.write_all(&[b'A'; 1024])?;
        }
        let bomb = encoder.finish()?;
        assert!(bomb.len() < 10 * 1024, "the compressed form should stay small, got {} bytes", bomb.len());

        let error = decompress_report(bomb.as_slice()).unwrap_err();
        assert!(error.to_string().contains("bigger than"), "unexpected error: {error}");
        Ok(())
    }
}
