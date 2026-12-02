# TLS reports email milter

## Introduction

This project contains a [milter](https://en.wikipedia.org/wiki/Milter) that discards SMTP TLS report emails that report
successes. All other emails are left untouched.

Section [4.4](https://datatracker.ietf.org/doc/html/rfc8460#section-4.4) of RFC 8460 describes the reports that other MTAs
can send you, and section [5.3](https://datatracker.ietf.org/doc/html/rfc8460#section-5.3) describes how they are delivered
by email.

Example DNS configuration:

    ;; ANSWER SECTION:
    _smtp._tls.example.com.       1800    IN      TXT     "v=TLSRPTv1; rua=mailto:postmaster@example.com"


In a typical report, you might see the following results:

    "policies": [{
      "policy": {
        "policy-type": "sts",
        "policy-string": ["version: STSv1","mode: enforce","mx: mail.example.com","max_age: 604800"],
        "policy-domain": "example.com",
        "mx-host": ["mail.example.com"]
      },
      "summary": {
        "total-successful-session-count": 3,
        "total-failure-session-count": 0
      }
    }]

The goal of this milter is to prevent those happy reports from reaching your inbox. The email is discarded, and an entry
is sent to the server's maillog:

    Dec 26 17:27:50 mail.example.com tls-report-milter[732]: TLS report from "Google Inc." for example.com[mail.example.com] matched 3 successful and 0 failed sessions between 2026-11-25 00:00:00 UTC and 2026-11-25 23:59:59 UTC, and doesn't report any failure.

Values taken from the report itself — the organization name, the policy domain, the list of MX hosts — are shortened to 120
characters and stripped of carriage returns, line feeds and control characters before being logged, so whoever sends a
report cannot fill the maillog with noise or forge extra log lines. Messages are also kept under the syslog datagram limit,
because an oversized datagram is thrown away by the kernel without ever being logged.

## Which emails are discarded

Only emails whose `Subject` matches the format of RFC 8460 section 5.3 are looked at, and only attachments whose filename
matches the ABNF of RFC 8460 section 5.1, that is `sender!policy-domain!begin-timestamp!end-timestamp[!unique-id].json` or
the same with a `.json.gz` extension. Everything else is handed back to the MTA untouched. A `Subject` folded over several
lines, which RFC 5322 section 2.2.3 allows, is unfolded before it is matched.

An email is discarded when every policy of every report it contains has a `total-failure-session-count` of 0 and carries no
`failure-details`. As soon as one failure is found, the email is let through. Every policy of every report is checked and
logged, so a report is only discarded when none of its policies reports a failure.

Anything the milter cannot parse — an email it cannot parse, an attachment it cannot decompress, a report that is not valid
JSON — is logged and left alone as well, so a report is never dropped because of a problem in the milter. A problem with one
attachment doesn't stop the other attachments of the same email from being read. A `policy-type` or a `result-type` that
isn't in RFC 8460 is accepted too, since IANA registers new ones over time.

Size is bounded: an email whose body goes over 16 MiB, or an attachment that would decompress past 8 MiB, is logged and
passed through unexamined, rather than deciding on partial data or letting the sender choose how much memory the milter
allocates.

The milter never answers `Accept`. It answers `Continue` at every stage and, when it decides to drop a report, `Discard` at
the end of the message only: accepting early would deliver the message before the other milters of the chain had a look at
it.

## Usage

    Usage: tls-report-milter [OPTIONS]

    Options:
    -s, --socket <SOCKET>
              Socket specification for the milter to listen to.
              inet:port@host – an IPv4 socket
              inet6:port@host – an IPv6 socket where port is a numeric port, and host can be either a hostname or an IP address
              {unix|local}:path – a UNIX domain socket at an absolute file system path
              [default: inet:3000@localhost]

    -h, --help
              Print help (see a summary with '-h')

    -V, --version
              Print version

Example:

     tls-report-milter -s inet:3333@localhost

Postfix configuration example:

    smtpd_milters = inet:localhost:3333

## Build

The project is written using standard Rust and Cargo logic.

    cargo build

## Testing
### Unit tests
Unit tests can be run with cargo:

    cargo test

### Acceptance tests
Acceptance tests are written in Lua and use [miltertest](http://www.opendkim.org/miltertest.8.html), which is part of
`OpenDKIM`.

Start the milter:

    tls-report-milter --socket "unix:/tmp/tls-report-milter-test.sock"

Run a test with `miltertest`:

    # miltertest -v -s tests/good_report_gz.lua
    miltertest: connected to 'unix:/tmp/tls-report-milter-test.sock', fd 3
    miltertest: header sent on fd 3, reply 'c'
    miltertest: header sent on fd 3, reply 'c'
    miltertest: header sent on fd 3, reply 'c'
    miltertest: header sent on fd 3, reply 'c'
    miltertest: header sent on fd 3, reply 'c'
    miltertest: header sent on fd 3, reply 'c'
    miltertest: header sent on fd 3, reply 'c'
    miltertest: header sent on fd 3, reply 'c'
    miltertest: header sent on fd 3, reply 'c'
    miltertest: header sent on fd 3, reply 'c'
    miltertest: header sent on fd 3, reply 'c'
    miltertest: header sent on fd 3, reply 'c'
    miltertest: header sent on fd 3, reply 'c'
    miltertest: header sent on fd 3, reply 'c'
    miltertest: header sent on fd 3, reply 'c'
    miltertest: header sent on fd 3, reply 'c'
    miltertest: header sent on fd 3, reply 'c'
    miltertest: header sent on fd 3, reply 'c'
    miltertest: header sent on fd 3, reply 'c'
    miltertest: 882 byte(s) of body sent on fd 3, reply 'c'
    miltertest: EOM sent on fd 3, reply 'd'
    miltertest: disconnected fd 3

`tests/run_tests.sh` starts the milter on the test socket, runs every Lua test in `tests/`, and reports one PASS or FAIL
line per test.
