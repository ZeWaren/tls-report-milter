local socket = "unix:/tmp/tls-report-milter-test.sock"

-- An ordinary email: its subject doesn't match the TLS report format of RFC 8460 section 5.3, so
-- the milter stops looking at it. It still answers Continue to every stage, and the report
-- extraction never runs on its body.
conn = mt.connect(socket)
assert(conn, "could not open connection")

local err = mt.header(conn, "From", "jambon@example.com")
assert(err == nil, err)
assert(mt.getreply(conn) == SMFIR_CONTINUE)

local err = mt.header(conn, "To", "poulet@example.com")
assert(err == nil, err)
assert(mt.getreply(conn) == SMFIR_CONTINUE)

local err = mt.header(conn, "Subject", "This is an email")
assert(err == nil, err)
assert(mt.getreply(conn) == SMFIR_CONTINUE)

local err = mt.header(conn, "Content-Type", "text/plain; charset=utf-8")
assert(err == nil, err)
assert(mt.getreply(conn) == SMFIR_CONTINUE)

-- The body of an ordinary email, big enough to be worth a couple of chunks:
for _ = 1, 3 do
    local err = mt.bodystring(conn, string.rep("Lorem ipsum dolor sit amet, consectetur adipiscing elit. ", 200))
    assert(err == nil, err)
end

-- A body that looks like a TLS report attachment is ignored too, because the decision was
-- already taken from the subject:
local err = mt.bodystring(conn, [[Content-Type: application/tlsrpt+gzip;
	name="google.com!example.net!1795564800!1795651199!001.json.gz"
Content-Transfer-Encoding: base64

H4sIANgRD2sC/3WRQWvDMAyF/0rwuSpOupbNp93Gzu2poxTjqJkhtoKtlHYl/31Kug7WbWCwJX9+
79m+KEqNjf7DsqcI0QZURr0QNS0Wr9HN1UzVlhGSjY2sXVRmmxjGHvsJrnS1grKEarnR2kxjK6cw
1v9Q1cIsn2Rs1TBTjiJbx+DjgQTLgTvgNkPCjhL72Dw3U5i5oyCq1zb4+h/jPZ5s6ASPyIJ31Hrn
MSvzdrkW5/EO1xXwuRujZc439AyZk5gKr46YsryJKdab9bEUIlCNpkAJmhyO9ckUwfq2nP80vfWr
+7497W0jEiv98Ki12n2b1iR8lCj3QvBOmccwf/r88tjJg+Y+BJumazKxbSH3zmHOh16WMo/f7KiP
IruYfSEHUeoT3u/rYdgNnwG6XtEiAgAA
]])
assert(err == nil, err)

local err = mt.eom(conn)
assert(err == nil, err)
assert(mt.getreply(conn) == SMFIR_CONTINUE)

local err = mt.disconnect(conn)
assert(err == nil, err)
