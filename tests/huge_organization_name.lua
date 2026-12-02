local utils = require("tests.utils")

local socket = "unix:/tmp/tls-report-milter-test.sock"

-- A report whose organization-name is 300000 characters long, ending with a fake log line.

-- The report doesn't contain any failure, so the email is discarded. The message logged
-- about it stays short enough to fit in a single syslog datagram, and on a single line:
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

H4sIAAAAAAAC/+3Qy2rbQBQG4FcRWkdBdi60WrXQtLsUkmyaxAQhK67Akow0NkmD373jXFqaNi9Q
vg+BRqNf55zRQ9oPi7JrfpSh6busK9s6LdKPAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADwH7kerrvTfpMc5EmeF49Xsmmq0LRJWI7Z
UK/6IWRtswz1cHU4nRXJ569nX04+JSenF2ff0r10XoY6G8puUafFQzqGMsZ3e7FC3Emn+fQ4m0yy
6dHFS/3L+FXdzd9ITQ+Ko/fxuky3e2nVd6GsQtZ0t32MjW1YZb/HarrFh0XfL5b1ftW3serztM38
jcY39V3ZrmK8q0OMr/plUzX1mBZXD08P97szPK2ycL/ajTaG8SV6n41hiE1jPt3Uw9j0XZGcX5xv
JjHR9vO6SOo46FDVu+e7ImnLZjnZ/7Ppy/709X55d1MuYonj/PBdnqezX03nfcx3cZTXhbLv/Rh2
w/yzz189ZvGHjuu2LYfHY4Y+lMtsXFdVPY6367iM93ikrOrXXSx7sPccuY2V1kP9+n2+3c62PwF7
ep68NZYEAA==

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

-- The milter is still in good shape afterwards: a normal report is still discarded:
local conn2 = mt.connect(socket)
assert(conn2, "could not open connection")

mail_text2 = [=[Return-Path: <3_l0IaxoKADsklobmiv-pjqm-qip-obmloqfkddlldib.Zlj@smtp-tls-reporting.bounces.google.com>
Delivered-To: user@example.com
Received: from mail1.example.net (unknown [10.2.0.140])
	by mx1.example.net (Postfix) with ESMTP id B56AA446B
	for <user@example.com>; Thu, 26 Nov 2026 17:27:50 +0100 (CET)
Authentication-Results: mx1.example.net;
	dkim=pass (2048-bit key; unprotected) header.d=google.com header.i=@google.com header.b=NqOYJXqr
Received: from mail2.example.net (unknown [10.25.0.1])
	by mail1.example.net (Postfix) with ESMTPS id AEA20895FA
	for <user@example.com>; Thu, 26 Nov 2026 16:27:50 +0000 (UTC)
Received: from mail1.example.net (unknown [10.2.0.140])
	by mx2.example.net (Postfix) with ESMTP id 48204109E7
	for <postmaster@example.net>; Thu, 26 Nov 2026 17:27:50 +0100 (CET)
Authentication-Results: mx2.example.net;
	dkim=pass (2048-bit key; unprotected) header.d=google.com header.i=@google.com header.b=NqOYJXqr
Received: from mail-oo1-f72.google.com (mail-oo1-f72.google.com [209.85.161.72])
	by mail1.example.net (Postfix) with ESMTPS id 3F81D895F9
	for <postmaster@example.net>; Thu, 26 Nov 2026 16:27:50 +0000 (UTC)
Received: by mail-oo1-f72.google.com with SMTP id 006d021491bc7-71ad455a8c1so3578747eaf.2
        for <postmaster@example.net>; Thu, 26 Nov 2026 08:27:50 -0800 (PST)
DKIM-Signature: v=1; a=rsa-sha256; c=relaxed/relaxed;
        d=google.com; s=20260707; t=1795710462; x=1796315262; darn=example.net;
        h=content-type:to:from:subject:message-id:tls-report-submitter
         :tls-report-domain:date:mime-version:from:to:cc:subject:date
         :message-id:reply-to:content-type;
        bh=1OhQEvZNO2oQ7e6PzdT9FEpL8iOqN2aUE9CRn3o9YmI=;
        b=NqOYJXqrs43aGf1XSsQ2m+LwtsINvUd9kSQpNxudx4JjjIqJKbdpgymMxAbXDWonr8
         sCe/ZeMIAYeFTtHoOcyE8GG20CCH+xYsdcG+8lTjjomVDWIs8GVbLvkqS8FLHqOZUixN
         EtDs3FhbwQhiuC7gU7hoW4qvaFifjJQ6YEc4fOGHTT0TQ2kFPL3Hx6mgg2o+z+OU2knb
         9mYlCW78PFCpDLS6KGuyJcyeTmrGAqRHe8EpmLuP03Qi7UcMrqVxrlbyCDdp8UNrk46h
         Eg7ornyLN0LT8O0/PfRaXqL99+1GMDuGOZMRqisCZbAeGswpYrgcpZwK+PaSPz593saC
         GkVA==
X-Google-DKIM-Signature: v=1; a=rsa-sha256; c=relaxed/relaxed;
        d=1e100.net; s=20260707; t=1795710462; x=1796315262;
        h=content-type:to:from:subject:message-id:tls-report-submitter
         :tls-report-domain:date:mime-version:x-gm-message-state:from:to:cc
         :subject:date:message-id:reply-to:content-type;
        bh=1OhQEvZNO2oQ7e6PzdT9FEpL8iOqN2aUE9CRn3o9YmI=;
        b=kAw8+eQrKGk1c0vg3hl/U39+jR0VNPn78RXIlhCj9UQjxYviUkOGvvIr3emy4DihLt
         jgd7NMRVx87jVjijpYoIoC7yYpkVRoR398DwZQUcqe0Ka3vaw/Xq8Vw1MnRytUbi2LLp
         oA/d6fSMqVT+J5ICwNx3f79g/Y+BNvOkwjinpOYKYi1xZjZcsVMetWsU0qp+bAhPGC43
         ef6TRlw848IDUizdWVHMvJWYMRo82f79NBifN0/ge4/fG8SnBk8BibX4SiBJMMU9UxrE
         9N60bHg+pyWdBhLU4KL9AcMX0KRu/X9QBL3NIdhtONQCo3OaQZdw8bFrI+xtyDzEIgVB
         fKUw==
X-Gm-Message-State: APuU4Z+jsyA/7tWWrZLKt+Mu9QzRSddKkvxl5cKJmWUDRrploFrcGKQp
	MCmik1npiibWGRJ/tIisaYJol5T/xh3d93gbGpStv79YLj5fGdAeLY3cJ+Jt/IfBH8uyH6Jk7wg
	WKzRVOvr3webX/LqHQMG4Ayln3hM+PHqYVFVxlvn453ayK8pybNq4+glqlNrvH7SjHFLnLg==
MIME-Version: 1.0
X-Received: by 2002:a05:6820:807:b0:71b:7d6f:d400 with SMTP id
 006d021491bc7-71b7d6fe3f2mr3882443eaf.22.1795710462519; Thu, 26 Nov 2026
 08:27:42 -0800 (PST)
Date: Thu, 26 Nov 2026 08:27:42 -0800
TLS-Report-Domain: example.net
TLS-Report-Submitter: google.com
Message-ID: <6b085dfe.00000000.8a703.bcf8tls@google.com>
Subject: Report Domain: example.net Submitter: google.com Report-ID: <2026.11.25T00.00.00Z+example.net@google.com>
From: noreply-smtp-tls-reporting@google.com
To: postmaster@example.net
Content-Type: multipart/report; boundary="0000000000003cf1ef0661306ce6"; report-type=tlsrpt
X-Spam-Status: No, score=-6.3 required=5.0 tests=DKIM_SIGNED,DKIM_VALID,
	DKIM_VALID_AU,RCVD_IN_MSPIKE_H3,RCVD_IN_MSPIKE_WL,RDNS_NONE,
	SPF_HELO_FAIL,USER_IN_DEF_DKIM_WL autolearn=no autolearn_force=no
	version=4.0.2
X-Spam-Checker-Version: SpamAssassin 4.0.2 (2025-08-27) on mx1.example.net

--0000000000003cf1ef0661306ce6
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

local headers, body = utils.extract_headers(mail_text2)

for name, value in pairs(headers) do
    local err = mt.header(conn2, name, value)
    assert(err == nil, err)
    assert(mt.getreply(conn2) == SMFIR_CONTINUE)
end

local err = mt.bodystring(conn2, body)
assert(err == nil, err)

local err = mt.eom(conn2)
assert(err == nil, err)
assert(mt.getreply(conn2) == SMFIR_DISCARD)

local err = mt.disconnect(conn2)
assert(err == nil, err)
