use crate::tlsrpt_report_model::{PolicyEntryType, TlsrptReport};

/// Upper bound on the length of the report fields copied into a log message. Those fields are
/// chosen by the sender, which could otherwise fill the log files with noise.
const MAX_LOG_FIELD_CHARS: usize = 120;

pub struct TLSReportEvaluationResult {
    pub result: bool,
    pub syslog_message: String,
}

/// Shorten a value taken from the report so that the log message stays a readable size
fn loggable(value: &str) -> String {
    let mut chars = value.chars();
    let shortened: String = chars.by_ref().take(MAX_LOG_FIELD_CHARS).collect();
    if chars.next().is_some() {
        return format!("{shortened} [...]");
    }
    shortened
}

/// Check a policy entry and return true if it doesn't report any failure:
fn check_summary(entry: &PolicyEntryType) -> bool {

    // The aggregate failure count is the authoritative counter of failed sessions:
    if entry.summary.total_failure_session_count != 0 {
        return false;
    }

    // A report can carry failure details without a matching aggregate count, those
    // are failures too:
    if let Some(details) = &entry.failure_details {
        if !details.is_empty() {
            return false;
        }
    }

    // If we couldn't find any fails, we're happy:
    true
}

/// Check a TLS report for failures and prepare a message to write to the log files
pub fn check_tlsrpt_report(document: &TlsrptReport, entry: &PolicyEntryType) -> TLSReportEvaluationResult {
    if check_summary(entry) {
        TLSReportEvaluationResult {
            result: true,
            syslog_message: format!("TLS report from \"{}\" for {}[{}] matched {} successful and {} failed sessions \
            between {} and {}, and doesn't report any failure.",
                                    loggable(&document.organization_name),
                                    loggable(&entry.policy.policy_domain),
                                    loggable(&entry.policy.mx_host.join(", ")),
                                    entry.summary.total_successful_session_count,
                                    entry.summary.total_failure_session_count,
                                    document.date_range.start_datetime,
                                    document.date_range.end_datetime)
        }
    } else {
        TLSReportEvaluationResult {
            result: false,
            syslog_message: format!("TLS report from \"{}\" for {}[{}] matched {} successful and {} failed sessions \
            between {} and {}, has failures.",
                                    loggable(&document.organization_name),
                                    loggable(&entry.policy.policy_domain),
                                    loggable(&entry.policy.mx_host.join(", ")),
                                    entry.summary.total_successful_session_count,
                                    entry.summary.total_failure_session_count,
                                    document.date_range.start_datetime,
                                    document.date_range.end_datetime)
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::fs;
    use std::error::Error;
    use serde_json::from_str;

    #[test]
    fn it_good_tls_report() -> Result<(), Box<dyn Error>> {
        let message: String = fs::read_to_string("tests/tlsrpt_reports/passing_tlsrpt_report.json")?;
        let document: TlsrptReport = from_str(message.as_str()).unwrap();
        let result = check_tlsrpt_report(&document, &document.policies[0]);
        assert!(result.result);
        assert_eq!(result.syslog_message, "TLS report from \"Google Inc.\" for example.net[mail1.example.net, mail2.example.net] matched 3 successful and 0 failed sessions between 2026-11-25 00:00:00 UTC and 2026-11-25 23:59:59 UTC, and doesn't report any failure.");
        Ok(())
    }

    #[test]
    fn it_failing_tls_report() -> Result<(), Box<dyn Error>> {
        let message: String = fs::read_to_string("tests/tlsrpt_reports/failing_tlsrpt_report.json")?;
        let document: TlsrptReport = from_str(message.as_str()).unwrap();
        let result = check_tlsrpt_report(&document, &document.policies[0]);
        assert!(!result.result);
        assert_eq!(result.syslog_message, "TLS report from \"Company-X\" for company-y.example[*.mail.company-y.example] matched 5326 successful and 303 failed sessions between 2016-04-01 00:00:00 UTC and 2016-04-01 23:59:59 UTC, has failures.");
        Ok(())
    }

    #[test]
    fn it_failing_tls_report_with_zero_count() -> Result<(), Box<dyn Error>> {
        // The aggregate count is zero but the report still carries a failure detail:
        let message: String = fs::read_to_string("tests/tlsrpt_reports/failing_tlsrpt_report_zero_count.json")?;
        let document: TlsrptReport = from_str(message.as_str()).unwrap();
        let result = check_tlsrpt_report(&document, &document.policies[0]);
        assert!(!result.result);
        Ok(())
    }

    #[test]
    fn it_shortens_the_fields_it_borrows_from_the_report() -> Result<(), Box<dyn Error>> {
        // The organization-name of this report is 300000 characters long and ends with a fake
        // log line: neither must end up verbatim in the message we are going to log:
        use crate::tlsrpt_email_parser::extract_reports_from_email;

        let email = fs::read_to_string("tests/tlsrpt_emails/report-with-huge-organization-name.eml")?;
        let extraction = extract_reports_from_email(email)?;
        assert_eq!(extraction.reports.len(), 1);
        let document: TlsrptReport = from_str(extraction.reports[0].as_str())?;
        let result = check_tlsrpt_report(&document, &document.policies[0]);
        assert!(result.result);
        assert!(result.syslog_message.len() < 600, "message is {} bytes long", result.syslog_message.len());
        assert!(!result.syslog_message.contains("FORGED ENTRY"));
        assert!(!result.syslog_message.contains('\r') && !result.syslog_message.contains('\n'));
        Ok(())
    }

    #[test]
    fn it_keeps_short_log_fields_verbatim() {
        // Shortening must not touch the values we normally see:
        assert_eq!(loggable("Google Inc."), "Google Inc.");
        let long = "x".repeat(MAX_LOG_FIELD_CHARS + 1);
        let shortened = loggable(long.as_str());
        assert_eq!(shortened.len(), MAX_LOG_FIELD_CHARS + " [...]".len());
        assert!(shortened.ends_with(" [...]"));
    }

    #[test]
    fn it_read_garbage_bytes() -> Result<(), Box<dyn Error>> {
        // Read some garbage and check that the JSON parser returns an error:
        let message: String = fs::read_to_string("tests/tlsrpt_reports/garbage_string.json")?;
        let result: Result<TlsrptReport, _> = from_str(message.as_str());
        assert!(result.is_err());
        Ok(())
    }
}
