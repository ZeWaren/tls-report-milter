local utils = require("tests.utils")

local socket = "unix:/tmp/tls-report-milter-test.sock"

-- A sender can attach a body far bigger than any TLS report. The milter stops storing it past
-- MAX_ACCUMULATED_BODY_BYTES and passes the email through unexamined, rather than deciding on an
-- incomplete body or growing its memory without limit.

conn = mt.connect(socket)
assert(conn, "could not open connection")

local mail_text = [=[Return-Path: <reports@example.com>
MIME-Version: 1.0
TLS-Report-Domain: example.net
TLS-Report-Submitter: google.com
Subject: Report Domain: example.net Submitter: google.com Report-ID: <2026.11.25T00.00.00Z+example.net@google.com>
From: noreply-smtp-tls-reporting@google.com
To: postmaster@example.net
Content-Type: multipart/report; boundary="0000000000003cf1ef0661306ce6"; report-type=tlsrpt
]=]

local headers, body = utils.extract_headers(mail_text)

for name, value in pairs(headers) do
    local err = mt.header(conn, name, value)
    assert(err == nil, err)
    assert(mt.getreply(conn) == SMFIR_CONTINUE)
end

-- 32 KiB at a time, just over the 16 MiB the milter is willing to keep. miltertest can't send a
-- body chunk of 64 KiB or more, hence the size:
local chunk = string.rep("A", 32768)
for i = 1, 520 do
    local err = mt.bodystring(conn, chunk)
    assert(err == nil, err)
    assert(mt.getreply(conn) == SMFIR_CONTINUE)
end

local err = mt.eom(conn)
assert(err == nil, err)
assert(mt.getreply(conn) == SMFIR_CONTINUE)

local err = mt.disconnect(conn)
assert(err == nil, err)

-- The milter is not affected by the email it refused to store: the next report is still read and
-- discarded:
local report = io.open("tests/tlsrpt_emails/real-report-1.eml", "r")
assert(report, "could not open the report fixture")
local mail_text2 = report:read("*a")
report:close()
mail_text2 = mail_text2:gsub("\r\n", "\n")

conn = mt.connect(socket)
assert(conn, "could not open connection")

local headers, body = utils.extract_headers(mail_text2)
for name, value in pairs(headers) do
    local err = mt.header(conn, name, value)
    assert(err == nil, err)
    assert(mt.getreply(conn) == SMFIR_CONTINUE)
end

local err = mt.bodystring(conn, body)
assert(err == nil, err)

local err = mt.eom(conn)
assert(err == nil, err)
assert(mt.getreply(conn) == SMFIR_DISCARD)

local err = mt.disconnect(conn)
assert(err == nil, err)
