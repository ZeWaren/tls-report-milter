local socket = "unix:/tmp/tls-report-milter-test.sock"

-- An email that is not a TLS report, whose body nevertheless contains everything a report needs.
-- The subject is what tells the milter to stop looking at it, and it arrives before the body: the
-- body must then be dropped instead of being accumulated, and none of the stages may fail. This
-- is also what used to shut the milter down, because the buffer of an ignored email had been
-- thrown away while the body callbacks still expected it.

conn = mt.connect(socket)
assert(conn, "could not open connection")

for name, value in pairs({
    From = "jambon@example.com",
    To = "postmaster@example.net",
    Subject = "My family vacations",
}) do
    local err = mt.header(conn, name, value)
    assert(err == nil, err)
    assert(mt.getreply(conn) == SMFIR_CONTINUE)
end

local body = [=[--0000000000003cf1ef0661306ce6
Content-Type: text/plain; charset="UTF-8"; format=flowed; delsp=yes

This is an aggregate TLS report from google.com

--0000000000003cf1ef0661306ce6
Content-Type: application/tlsrpt+gzip; 
	name="google.com!example.net!1795564800!1795651199!001.json.gz"
Content-Disposition: attachment; 
	filename="google.com!example.net!1795564800!1795651199!001.json.gz"
Content-Transfer-Encoding: base64

H4sIANgRD2sC/3WRQWvDMAyF/0rwuSpOupbNp93Gzu2poxTjqJkhtoKtlHYl/31Kug7WbWCwJX9+
79m+KEqNjf7DsqcI0QZURr0QNS0Wr9HN1UzVlhGSjY1sXVRmmxjGHvsJrnS1grKEarnR2kxjK6cw
1v9Q1cIsn2Rs1TBTjiJbx+DjgQTLgTvgNkPCjhL72Dw3U5i5oyCq1zb4+h/jPZ5s6ASPyIJ31Hrn
MSvzdrkW5/EO1xXwuRujZc439AyZk5gKr46YsryJKdab9bEUIlCNpkAJmhyO9ckUwfq2nP80vfWr
+7497W0jEiv98Ki12n2b1iR8lCj3QvBOmccwf/r88tjJg+Y+BJumazKxbSH3zmHOh16WMo/f7KiP
IruYfSEHUeoT3u/rYdgNnwG6XtEiAgAA
--0000000000003cf1ef0661306ce6--
]=]
local err = mt.bodystring(conn, body)
assert(err == nil, err)

local err = mt.eom(conn)
assert(err == nil, err)
assert(mt.getreply(conn) == SMFIR_CONTINUE)

local err = mt.disconnect(conn)
assert(err == nil, err)

-- The milter must still be usable, and unaffected by the email it just ignored: a real report is
-- discarded as usual.
conn = mt.connect(socket)
assert(conn, "could not open connection")

local err = mt.header(conn, "Subject", "Report Domain: example.net Submitter: google.com Report-ID: <2026.11.25T00.00.00Z+example.net@google.com>")
assert(err == nil, err)
assert(mt.getreply(conn) == SMFIR_CONTINUE)

local err = mt.header(conn, "Content-Type", "multipart/report; boundary=\"0000000000003cf1ef0661306ce6\"; report-type=tlsrpt")
assert(err == nil, err)
assert(mt.getreply(conn) == SMFIR_CONTINUE)

local err = mt.bodystring(conn, body)
assert(err == nil, err)

local err = mt.eom(conn)
assert(err == nil, err)
assert(mt.getreply(conn) == SMFIR_DISCARD)

local err = mt.disconnect(conn)
assert(err == nil, err)
