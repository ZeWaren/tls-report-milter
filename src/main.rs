use std::process;
use std::sync::{LazyLock, Mutex};
use clap::Parser;
use milter::{on_body, on_close, on_eom, on_header, Context, Milter, Status};
use regex::Regex;
use serde_json::from_str;
use crate::tlsrpt_email_parser::extract_reports_from_email;
use crate::tlsrpt_report_model::TlsrptReport;
use crate::tlsrpt_report_process::check_tlsrpt_report;
extern crate syslog;
use syslog::{Facility, Formatter3164, Logger, LoggerBackend, Severity};

mod tlsrpt_report_model;
mod tlsrpt_report_process;
mod tlsrpt_email_parser;

#[derive(Parser, Debug)]
#[command(version, about, long_about = None)]
/// A milter that discards passing TLS reports
struct Args {
    /// Socket specification for the milter to listen to.
    ///
    /// inet:port@host – an IPv4 socket OR
    /// inet6:port@host – an IPv6 socket where port is a numeric port, and host can be either a hostname or an IP address  OR
    /// {unix|local}:path – a UNIX domain socket at an absolute file system path
    #[arg(short, long, default_value = "inet:3000@localhost")]
    socket: String,
}

/// Upper bound on the number of body bytes kept for one email. TLS reports are small: a bigger
/// email is not worth examining, and without a limit a sender could make the milter allocate as
/// much memory as it likes.
const MAX_ACCUMULATED_BODY_BYTES: usize = 16 * 1024 * 1024;

/// syslog messages are datagrams: one bigger than the socket buffer is thrown away by the kernel
/// without ever being logged, so messages are shortened beforehand.
const MAX_SYSLOG_MESSAGE_BYTES: usize = 2048;

/// Appended to a message that had to be shortened.
const TRUNCATION_MARKER: &str = " [...]";

/// Stores the data sent part by part by the milter:
struct EmailBuffer {
    headers: String,
    body: Vec<u8>,
    /// The subject showed that this email is not a TLS report: it is passed through without
    /// storing or looking at the rest of it.
    ignored: bool,
    /// The body went over `MAX_ACCUMULATED_BODY_BYTES`: what was stored is incomplete, so the
    /// email is passed through unexamined.
    oversize: bool,
}

fn main() {

    let args = Args::parse();

    Milter::new(args.socket.as_str())
        .name("tls-report-milter")
        .on_header(header_callback)
        .on_body(body_callback)
        .on_eom(eom_callback)
        .on_abort(abort_callback)
        .on_close(close_callback)
        .run()
        .expect("milter execution failed");
}

/// The `Subject` of a TLS report, as prescribed by RFC 8460 section 5.3. The `Report-ID` must
/// contain an `@`, which is what tells a report apart from an ordinary email that happens to
/// start with "Report Domain:".
static TLS_REPORT_SUBJECT: LazyLock<Regex> = LazyLock::new(|| {
    Regex::new(r"(?i)^Report\s+Domain:\s+\S+\s+Submitter:\s+\S+\s+Report-ID:\s*\S+@\S+>?$").unwrap()
});

#[on_header(header_callback)]
fn handle_header(mut context: Context<EmailBuffer>, header: &str, value: &str) -> milter::Result<Status> {

    // Initialize the context if it's empty:
    if context.data.borrow_mut().is_none() {
        let email_buffer = EmailBuffer {
            headers: String::new(),
            body: Vec::new(),
            ignored: false,
            oversize: false,
        };
        context.data.replace(email_buffer)?;
    }

    // The borrow goes in a variable of its own, otherwise the temporary is dropped before the
    // buffer can be written to:
    let mut data = context.data.borrow_mut();
    let Some(buffer) = data.as_mut() else {
        return Ok(Status::Continue);
    };

    if header.eq_ignore_ascii_case("subject") {
        // If the subject doesn't match the format of a TLS report, we stop looking at this email,
        // and we pass it forward. The data stays in the context until the message is over, so
        // that the `close` stage is not the only thing standing between an email and a leak.
        // Reference: https://datatracker.ietf.org/doc/html/rfc8460#section-5.3
        if !buffer.ignored && !is_tls_report_subject(value) {
            buffer.ignored = true;
        }
    }

    // Only the headers of an email we're still interested in are worth keeping:
    if !buffer.ignored {
        buffer.headers.push_str(header);
        buffer.headers.push_str(": ");
        buffer.headers.push_str(value);
        buffer.headers.push_str("\r\n");
    }

    // Never answer Accept here: that would deliver the message without letting the other milters
    // of the chain have a look at it.
    Ok(Status::Continue)
}

/// Unfold a header value: an MTA can hand over a value folded over several lines
/// (RFC 5322 section 2.2.3), and runs of whitespace carry no meaning, so the value is matched as
/// a single line of single-spaced words.
fn normalize_header_value(value: &str) -> String {
    value.split_whitespace().collect::<Vec<&str>>().join(" ")
}

/// Decide whether a `Subject` is the subject of a TLS report
fn is_tls_report_subject(value: &str) -> bool {
    TLS_REPORT_SUBJECT.is_match(normalize_header_value(value).as_str())
}

#[on_body(body_callback)]
fn handle_body(mut context: Context<EmailBuffer>, content_chunk: &[u8]) -> milter::Result<Status> {

    let mut data = context.data.borrow_mut();
    let Some(buffer) = data.as_mut() else {
        // Nothing was ever stored for this email => there is nothing to accumulate:
        return Ok(Status::Continue);
    };

    // Either way we're not going to look at this email, so there's no reason to store its body:
    if buffer.ignored || buffer.oversize {
        return Ok(Status::Continue);
    }

    // Stop accumulating past a sensible limit, and let the email through unexamined rather than
    // make a decision on an incomplete body:
    if buffer.body.len() + content_chunk.len() > MAX_ACCUMULATED_BODY_BYTES {
        buffer.oversize = true;
        return Ok(Status::Continue);
    }

    buffer.body.extend_from_slice(content_chunk);

    Ok(Status::Continue)
}

#[on_eom(eom_callback)]
fn handle_eom(mut context: Context<EmailBuffer>) -> milter::Result<Status> {

    // Take the data we accumulated previously, releasing it from the context:
    let Some(mail_data) = context.data.take()? else {
        // Nothing was ever stored for this email => let it continue, with a line in the maillog so
        // that it is clear the milter did see the email:
        log_message(
            Severity::LOG_NOTICE,
            "Email ended without any headers reaching the milter, passing it through without checking it",
        );
        return Ok(Status::Continue);
    };

    // This email is not a TLS report => let it through. The maillog still gets a line, otherwise
    // an ordinary email leaves no trace at all and the maillog gives no way of telling whether the
    // milter ran. The subject, which the sender chooses, stays out of the log:
    if mail_data.ignored {
        log_message(Severity::LOG_NOTICE, "Email is not a TLS report, passing it through without checking it");
        return Ok(Status::Continue);
    }

    // We stopped storing the body before its end, so we know nothing about this email:
    if mail_data.oversize {
        log_message(
            Severity::LOG_WARNING,
            format!("TLS report email has a body of more than {MAX_ACCUMULATED_BODY_BYTES} bytes, passing it through without checking it").as_str(),
        );
        return Ok(Status::Continue);
    }

    // Rebuild the email as a single string, ready to be parsed. The headers already end with a
    // CRLF, so one CRLF is enough to separate them from the body:
    let mail_body = String::from_utf8_lossy(&mail_data.body);
    let mail_string = format!("{}\r\n{}", mail_data.headers, mail_body);

    // Extract the reports from the email:
    let extraction = match extract_reports_from_email(mail_string) {
        Ok(extraction) => extraction,
        Err(error) => {
            // Something went wrong => let the email continue:
            log_message(Severity::LOG_ERR, format!("Could not extract reports from email: {error}").as_str());
            return Ok(Status::Continue);
        }
    };

    // A report we couldn't read is reason enough to let the email through, but the reports that
    // could be read are still checked and logged:
    for problem in &extraction.problems {
        log_message(Severity::LOG_WARNING, problem);
    }

    if extraction.reports.is_empty() {
        // No reports in the email => let the email continue:
        log_message(Severity::LOG_NOTICE, "TLS report email doesn't contain any reports");
        return Ok(Status::Continue);
    }

    let mut has_failures = false;
    for report in &extraction.reports {
        // Parse the JSON:
        let document: TlsrptReport = match from_str(report.as_str()) {
            Ok(document) => document,
            Err(error) => {
                // Something went wrong => let the email continue:
                log_message(Severity::LOG_ERR, format!("Could not parse TLS report JSON: {error}").as_str());
                return Ok(Status::Continue);
            }
        };

        if document.policies.is_empty() {
            // No policy in the report => it tells us nothing, let the email continue:
            log_message(
                Severity::LOG_WARNING,
                format!("TLS report \"{}\" doesn't contain any policy", document.report_id).as_str(),
            );
            return Ok(Status::Continue);
        }

        // Check every policy of the report, and log each one of them: a report is only discarded
        // when none of its policies reports a failure, so the loop must not stop at the first one.
        for policy in &document.policies {
            let policy_result = check_tlsrpt_report(&document, policy);
            let severity = if policy_result.result { Severity::LOG_NOTICE } else { Severity::LOG_WARNING };
            log_message(severity, &policy_result.syslog_message);
            if !policy_result.result {
                has_failures = true;
            }
        }
    }

    if has_failures {
        // At least one policy of the email reports failures => let the email through:
        return Ok(Status::Continue);
    }

    // We didn't meet any failure into any of the reports, we can discard the email.
    Ok(Status::Discard)
}

#[milter::on_abort(abort_callback)]
fn handle_abort(mut ctx: Context<EmailBuffer>) -> milter::Result<Status> {
    let _ = ctx.data.take();
    Ok(Status::Continue)
}

/// The connection is over: release what's left of the context. An email that reaches neither
/// `eom` nor `abort`, for example one that ends in a SMTP error, would otherwise leak its body.
#[on_close(close_callback)]
fn handle_close(mut ctx: Context<EmailBuffer>) -> milter::Result<Status> {
    let _ = ctx.data.take();
    Ok(Status::Continue)
}

/// The syslog connection is opened once, on the first message: opening a new datagram socket for
/// every message is wasteful, and the writer isn't thread safe, hence the mutex around it.
static SYSLOG: LazyLock<Option<Mutex<Logger<LoggerBackend, Formatter3164>>>> = LazyLock::new(|| {
    let formatter = Formatter3164 {
        facility: Facility::LOG_MAIL,
        hostname: None,
        process: "tls-report-milter".into(),
        pid: process::id(),
    };

    match syslog::unix(formatter) {
        Ok(writer) => Some(Mutex::new(writer)),
        Err(_) => None,
    }
});

/// Write a string to the mail log through syslog at the given severity. Falls back to stderr when
/// syslog cannot be reached or written to, so a message is never dropped in silence, and never
/// panics: panicking in a callback shuts the whole milter down.
fn log_message(severity: Severity, message: &str) {
    let message = sanitize_syslog_message(message);

    let Some(writer) = SYSLOG.as_ref() else {
        eprintln!("{message}");
        return;
    };

    // Another thread can have panicked while holding the lock; the writer is still usable, so the
    // poisoning is ignored:
    let mut writer = writer.lock().unwrap_or_else(|poisoned| poisoned.into_inner());

    let result = match severity {
        Severity::LOG_ERR => writer.err(message.as_str()),
        Severity::LOG_WARNING => writer.warning(message.as_str()),
        _ => writer.notice(message.as_str()),
    };

    if let Err(error) = result {
        eprintln!("could not write message to syslog: {error}");
    }
}

/// Make a message safe to put in a single syslog entry. A message containing a CR or a LF forges
/// extra lines in the mail log, and parts of a report, such as the organization name, are chosen
/// by whoever sends it. An oversized message is cut down, as the kernel would drop it whole.
fn sanitize_syslog_message(message: &str) -> String {
    let (message, truncated) = if message.len() > MAX_SYSLOG_MESSAGE_BYTES {
        // Leave room for the marker, and don't cut in the middle of a multi-byte character:
        let mut end = MAX_SYSLOG_MESSAGE_BYTES - TRUNCATION_MARKER.len();
        while !message.is_char_boundary(end) {
            end -= 1;
        }
        (&message[..end], true)
    } else {
        (message, false)
    };

    let mut sanitized = String::with_capacity(message.len() + TRUNCATION_MARKER.len());
    for c in message.chars() {
        if c == '\r' || c == '\n' || c == '\t' || c == '\0' {
            sanitized.push(' ');
        } else if c.is_control() {
            sanitized.push('?');
        } else {
            sanitized.push(c);
        }
    }

    if truncated {
        sanitized.push_str(TRUNCATION_MARKER);
    }
    sanitized
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn it_recognises_the_subject_of_a_tls_report() {
        assert!(is_tls_report_subject(
            "Report Domain: example.net Submitter: google.com Report-ID: <2026.11.25T00.00.00Z+example.net@google.com>"
        ));
        // RFC 8460 section 5.3.1: the subject is allowed to be folded over several lines:
        assert!(is_tls_report_subject(
            "Report Domain: example.net\r\n  Submitter: mail.sender.example.com\r\n  Report-ID: <735ff.e317+bf22029@example.net>"
        ));
    }

    #[test]
    fn it_rejects_the_subject_of_an_ordinary_email() {
        assert!(!is_tls_report_subject("My family vacations"));
        assert!(!is_tls_report_subject("Report Domain: example.net Submitter: google.com"));
        // It looks like a report, but the Report-ID is not an identifier:
        assert!(!is_tls_report_subject("Report Domain: example.net Submitter: google.com Report-ID: nope"));
    }

    #[test]
    fn it_matches_a_long_subject_in_full() {
        // A Submitter written as a URL over a long policy domain makes the subject much longer
        // than any field copied into the log. It is matched as it arrived:
        let subject = "Report Domain: very-long-domain-name-for-testing.example.net Submitter: \
        https://mail.google.com Report-ID: <2026.11.25T00.00.00Z+very-long-domain-name-for-testing.example.net@google.com>";
        assert!(subject.len() > 120);
        assert!(is_tls_report_subject(subject));
    }

    #[test]
    fn it_keeps_a_syslog_message_on_a_single_line() {
        let sanitized = sanitize_syslog_message("TLS report\r\nDec 26 17:27:50 host fake[1]: FORGED LOG ENTRY");
        assert!(!sanitized.contains('\r') && !sanitized.contains('\n'));
        assert!(sanitized.contains("FORGED LOG ENTRY"));
    }

    #[test]
    fn it_shortens_an_oversized_syslog_message() {
        let sanitized = sanitize_syslog_message(&"A".repeat(300 * 1024));
        assert!(sanitized.len() <= MAX_SYSLOG_MESSAGE_BYTES);
        assert!(sanitized.ends_with(TRUNCATION_MARKER));

        // The same, with a multi-byte character straddling the cut so that it isn't split:
        let message = "a".repeat(MAX_SYSLOG_MESSAGE_BYTES - 5) + "ééé";
        let sanitized = sanitize_syslog_message(message.as_str());
        assert!(sanitized.len() <= MAX_SYSLOG_MESSAGE_BYTES);
        assert!(sanitized.ends_with(TRUNCATION_MARKER));
    }
}
