local socket = "unix:/tmp/tls-report-milter-test.sock"

--mt.startfilter("target/debug/tls-report-milter", "-s", socket)
--mt.sleep(1)

-- A subject that doesn't match the TLS report format of RFC 8460 section 5.3: the milter is
-- no longer interested in the email, but it must not answer Accept either, because that would
-- deliver the message without letting the other milters of the chain see it.
conn = mt.connect(socket)
assert(conn, "could not open connection")

local err = mt.header(conn, "Subject", "My family vacations")
assert(err == nil, err)
assert(mt.getreply(conn) == SMFIR_CONTINUE)

local err = mt.disconnect(conn)
assert(err == nil, err)

-- A subject that does match: the email stays under evaluation.
conn = mt.connect(socket)
assert(conn, "could not open connection")

local err = mt.header(conn, "Subject", "Report Domain: example.net Submitter: google.com Report-ID: <2026.11.25T00.00.00Z+example.net@google.com>")
assert(err == nil, err)
assert(mt.getreply(conn) == SMFIR_CONTINUE)

local err = mt.disconnect(conn)
assert(err == nil, err)
