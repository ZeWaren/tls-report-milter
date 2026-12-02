local utils = require("tests.utils")

local socket = "unix:/tmp/tls-report-milter-test.sock"

-- An email with a corrupt gzip attachment followed by a readable report.

-- The corrupt attachment is logged as a problem but must not hide the valid report, which
-- reports no failure: the email is discarded:
local conn1 = mt.connect(socket)
assert(conn1, "could not open connection")

mail_text1 = [=[Return-Path: <3_l0IaxoKADsklobmiv-pjqm-qip-obmloqfkddlldib.Zlj@smtp-tls-reporting.bounces.google.com>
Delivered-To: user@example.com
Received: from mail1.example.net (unknown [10.2.0.140]) by mx1.example.net (Postfix) with ESMTP id B56AA446B for <user@example.com>; Thu, 26 Nov 2026 17:27:50 +0100 (CET)
Received: from mail-oo1-f72.google.com (mail-oo1-f72.google.com [209.85.161.72]) by mail1.example.net (Postfix) with ESMTPS id 3F81D895F9 for <postmaster@example.net>; Thu, 26 Nov 2026 16:27:50 +0000 (UTC)
MIME-Version: 1.0
Date: Thu, 26 Nov 2026 08:27:42 -0800
TLS-Report-Domain: example.net
TLS-Report-Submitter: google.com
Message-ID: <6b085dfe.00000000.8a703.bcf8tls@google.com>
Subject: Report Domain: example.net Submitter: google.com Report-ID: <2026.11.25T00.00.00Z+example.net@google.com>
From: noreply-smtp-tls-reporting@google.com
To: postmaster@example.net
Content-Type: multipart/report; boundary="0000000000003cf1ef0661306ce6"; report-type=tlsrpt

--0000000000003cf1ef0661306ce6
Content-Type: text/plain; charset="UTF-8"; format=flowed; delsp=yes

This is an aggregate TLS report from google.com

--0000000000003cf1ef0661306ce6
Content-Type: application/tlsrpt+gzip; 
	name="google.com!example.net!1795564800!1795651199!001.json.gz"
Content-Disposition: attachment; 
	filename="google.com!example.net!1795564800!1795651199!001.json.gz"
Content-Transfer-Encoding: base64

bm90IGd6aXAgYXQgYWxs

--0000000000003cf1ef0661306ce6
Content-Type: application/tlsrpt+json; 
	name="google.com!example.net!1795564800!1795651199!002.json"
Content-Disposition: attachment; 
	filename="google.com!example.net!1795564800!1795651199!002.json"
Content-Transfer-Encoding: base64

eyJvcmdhbml6YXRpb24tbmFtZSI6Ikdvb2dsZSBJbmMuIiwiZGF0ZS1yYW5nZSI6eyJzdGFydC1k
YXRldGltZSI6IjIwMjYtMTEtMjVUMDA6MDA6MDBaIiwiZW5kLWRhdGV0aW1lIjoiMjAyNi0xMS0y
NVQyMzo1OTo1OVoifSwiY29udGFjdC1pbmZvIjoic210cC10bHMtcmVwb3J0aW5nQGdvb2dsZS5j
b20iLCJyZXBvcnQtaWQiOiIyMDI2LTExLTI1VDAwOjAwOjAwWl9leGFtcGxlLm5ldCIsInBvbGlj
aWVzIjpbeyJwb2xpY3kiOnsicG9saWN5LXR5cGUiOiJzdHMiLCJwb2xpY3ktc3RyaW5nIjpbInZl
cnNpb246IFNUU3YxIiwibW9kZTogZW5mb3JjZSIsIm14OiBtYWlsMS5leGFtcGxlLm5ldCIsIm14
OiBtYWlsMi5leGFtcGxlLm5ldCIsIm1heF9hZ2U6IDYwNDgwMCJdLCJwb2xpY3ktZG9tYWluIjoi
ZXhhbXBsZS5uZXQiLCJteC1ob3N0IjpbIm1haWwxLmV4YW1wbGUubmV0IiwibWFpbDIuZXhhbXBs
ZS5uZXQiXX0sInN1bW1hcnkiOnsidG90YWwtc3VjY2Vzc2Z1bC1zZXNzaW9uLWNvdW50IjozLCJ0
b3RhbC1mYWlsdXJlLXNlc3Npb24tY291bnQiOjB9fV19

--0000000000003cf1ef0661306ce6--
]=]

local headers, body = utils.extract_headers(mail_text1)

for name, value in pairs(headers) do
    local err = mt.header(conn1, name, value)
    assert(err == nil, err)
    assert(mt.getreply(conn1) == SMFIR_CONTINUE)
end

local err = mt.bodystring(conn1, body)
assert(err == nil, err)

local err = mt.eom(conn1)
assert(err == nil, err)
assert(mt.getreply(conn1) == SMFIR_DISCARD)

local err = mt.disconnect(conn1)
assert(err == nil, err)
