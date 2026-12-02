local socket = "unix:/tmp/tls-report-milter-test.sock"

-- Two emails on the same connection: the data the milter accumulates for an email has to be
-- released once that email is over, otherwise this second email would be judged on the
-- contents of the first one.

conn = mt.connect(socket)
assert(conn, "could not open connection")

-- First email reports failures: it must reach the inbox.

assert(mt.header(conn, "Return-Path", "<3_l0IaxoKADsklobmiv-pjqm-qip-obmloqfkddlldib.Zlj@smtp-tls-reporting.bounces.google.com>") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "Delivered-To", "user@example.com") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "Received", "from mail1.example.net (unknown [10.2.0.140]) by mx1.example.net (Postfix) with ESMTP id B56AA446B for <user@example.com>; Thu, 26 Nov 2026 17:27:50 +0100 (CET)") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "Authentication-Results", "mx1.example.net; dkim=pass (2048-bit key; unprotected) header.d=google.com header.i=@google.com header.b=NqOYJXqr") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "Received", "from mail2.example.net (unknown [10.25.0.1]) by mail1.example.net (Postfix) with ESMTPS id AEA20895FA for <user@example.com>; Thu, 26 Nov 2026 16:27:50 +0000 (UTC)") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "Received", "from mail1.example.net (unknown [10.2.0.140]) by mx2.example.net (Postfix) with ESMTP id 48204109E7 for <postmaster@example.net>; Thu, 26 Nov 2026 17:27:50 +0100 (CET)") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "Authentication-Results", "mx2.example.net; dkim=pass (2048-bit key; unprotected) header.d=google.com header.i=@google.com header.b=NqOYJXqr") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "Received", "from mail-oo1-f72.google.com (mail-oo1-f72.google.com [209.85.161.72]) by mail1.example.net (Postfix) with ESMTPS id 3F81D895F9 for <postmaster@example.net>; Thu, 26 Nov 2026 16:27:50 +0000 (UTC)") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "Received", "by mail-oo1-f72.google.com with SMTP id 006d021491bc7-71ad455a8c1so3578747eaf.2 for <postmaster@example.net>; Thu, 26 Nov 2026 08:27:50 -0800 (PST)") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "DKIM-Signature", "v=1; a=rsa-sha256; c=relaxed/relaxed; d=google.com; s=20260707; t=1795710462; x=1796315262; darn=example.net; h=content-type:to:from:subject:message-id:tls-report-submitter :tls-report-domain:date:mime-version:from:to:cc:subject:date :message-id:reply-to:content-type; bh=1OhQEvZNO2oQ7e6PzdT9FEpL8iOqN2aUE9CRn3o9YmI=; b=NqOYJXqrs43aGf1XSsQ2m+LwtsINvUd9kSQpNxudx4JjjIqJKbdpgymMxAbXDWonr8 sCe/ZeMIAYeFTtHoOcyE8GG20CCH+xYsdcG+8lTjjomVDWIs8GVbLvkqS8FLHqOZUixN EtDs3FhbwQhiuC7gU7hoW4qvaFifjJQ6YEc4fOGHTT0TQ2kFPL3Hx6mgg2o+z+OU2knb 9mYlCW78PFCpDLS6KGuyJcyeTmrGAqRHe8EpmLuP03Qi7UcMrqVxrlbyCDdp8UNrk46h Eg7ornyLN0LT8O0/PfRaXqL99+1GMDuGOZMRqisCZbAeGswpYrgcpZwK+PaSPz593saC GkVA==") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "X-Google-DKIM-Signature", "v=1; a=rsa-sha256; c=relaxed/relaxed; d=1e100.net; s=20260707; t=1795710462; x=1796315262; h=content-type:to:from:subject:message-id:tls-report-submitter :tls-report-domain:date:mime-version:x-gm-message-state:from:to:cc :subject:date:message-id:reply-to:content-type; bh=1OhQEvZNO2oQ7e6PzdT9FEpL8iOqN2aUE9CRn3o9YmI=; b=kAw8+eQrKGk1c0vg3hl/U39+jR0VNPn78RXIlhCj9UQjxYviUkOGvvIr3emy4DihLt jgd7NMRVx87jVjijpYoIoC7yYpkVRoR398DwZQUcqe0Ka3vaw/Xq8Vw1MnRytUbi2LLp oA/d6fSMqVT+J5ICwNx3f79g/Y+BNvOkwjinpOYKYi1xZjZcsVMetWsU0qp+bAhPGC43 ef6TRlw848IDUizdWVHMvJWYMRo82f79NBifN0/ge4/fG8SnBk8BibX4SiBJMMU9UxrE 9N60bHg+pyWdBhLU4KL9AcMX0KRu/X9QBL3NIdhtONQCo3OaQZdw8bFrI+xtyDzEIgVB fKUw==") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "X-Gm-Message-State", "APuU4Z+jsyA/7tWWrZLKt+Mu9QzRSddKkvxl5cKJmWUDRrploFrcGKQp MCmik1npiibWGRJ/tIisaYJol5T/xh3d93gbGpStv79YLj5fGdAeLY3cJ+Jt/IfBH8uyH6Jk7wg WKzRVOvr3webX/LqHQMG4Ayln3hM+PHqYVFVxlvn453ayK8pybNq4+glqlNrvH7SjHFLnLg==") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "MIME-Version", "1.0") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "X-Received", "by 2002:a05:6820:807:b0:71b:7d6f:d400 with SMTP id 006d021491bc7-71b7d6fe3f2mr3882443eaf.22.1795710462519; Thu, 26 Nov 2026 08:27:42 -0800 (PST)") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "Date", "Thu, 26 Nov 2026 08:27:42 -0800") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "TLS-Report-Domain", "example.net") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "TLS-Report-Submitter", "google.com") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "Message-ID", "<6b085dfe.00000000.8a703.bcf8tls@google.com>") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "Subject", "Report Domain: example.net Submitter: google.com Report-ID: <2026.11.25T00.00.00Z+example.net@google.com>") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "From", "noreply-smtp-tls-reporting@google.com") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "To", "postmaster@example.net") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "Content-Type", "multipart/report; boundary=\"0000000000003cf1ef0661306ce6\"; report-type=tlsrpt") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "X-Spam-Status", "No, score=-6.3 required=5.0 tests=DKIM_SIGNED,DKIM_VALID, DKIM_VALID_AU,RCVD_IN_MSPIKE_H3,RCVD_IN_MSPIKE_WL,RDNS_NONE, SPF_HELO_FAIL,USER_IN_DEF_DKIM_WL autolearn=no autolearn_force=no version=4.0.2") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "X-Spam-Checker-Version", "SpamAssassin 4.0.2 (2025-08-27) on mx1.example.net") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.bodystring(conn, [=[
--0000000000003cf1ef0661306ce6
Content-Type: text/plain; charset="UTF-8"; format=flowed; delsp=yes

This is an aggregate TLS report from google.com

--0000000000003cf1ef0661306ce6
Content-Type: application/tlsrpt+gzip; 
	name="google.com!company-y.example!1459468800!1459555199!001.json.gz"
Content-Disposition: attachment; 
	filename="google.com!company-y.example!1459468800!1459555199!001.json.gz"
Content-Transfer-Encoding: base64

H4sIAH3zDmsC/5VTYWvbMBD9K0EfR+TKduwmgrGN1mwfxlbSMLKOYhRJScVsy0hycBby33eynXWk
TddhgSTfu7und3d7pM2GVeoXc0pXuGKlRBRd6bJm1Q4v0RgJ5iQ2rNqAYY+sY8Zh/8+pDhqRMMVk
gkm4IIR26w68ZCXOoKKYJjNYd+gwRlxXjnGHVbXWALPOYiNrbZyqNu/5wKINZMvKupAQt7diJQCd
kDSZRJccR7GI8eSSM7xKJcGzSSoZkVM+WXmXWheKK2kR/bHvLzv/kv6E3a6WfeYjdIetM5Af8Ggr
jQVd6Oh2cbsNAVFqIenISesZ+ntLR2+CkqkiONLd/UW3ZG3ONuAxTSeEoPs/KYQGnwoSP+vV4gdt
HVjPhgbtbFOWzHRvcdqxAtuGc2ntuoEj7L6eXDcVxEniKB0PqDUEbIw8hcQkhphHo5AOTr1kRtqm
cEehuITirBX3XSHbWhkpgLGFeoMguHQMq7orOAmpWE0pW3EBPRFGlIZd/bhU2w7aP3LouLINz6vo
WUlxyjgk5DA+pdf1pyssrrQDQWrfLa9kGP+LYXSe4aPTEDsOSBCGcZCkZ/kDgTFiQig/eVAYPwOm
7OYQQjw4V1t6cdE3vA2eDMNgyb3bOyXevmoangq2ZYUS/fAPxX9OrHA2DZIwAMmDNHrxvdMXJcQr
xn829f+WOn7sTCOZ7QzCR1wmZJZ/y7P5PL+Zf11+z28+LD7ln7MvH2HLlldZdp1do8M9fL8BS1nW
reoEAAA=

--0000000000003cf1ef0661306ce6--
]=]) == nil)
assert(mt.eom(conn) == nil)

-- First email reports failures: Continue lets it through to the inbox:
assert(mt.getreply(conn) == SMFIR_CONTINUE)

-- Second email reports no failure: it must be discarded.

assert(mt.header(conn, "Return-Path", "<3_l0IaxoKADsklobmiv-pjqm-qip-obmloqfkddlldib.Zlj@smtp-tls-reporting.bounces.google.com>") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "Delivered-To", "user@example.com") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "Received", "from mail1.example.net (unknown [10.2.0.140]) by mx1.example.net (Postfix) with ESMTP id B56AA446B for <user@example.com>; Thu, 26 Nov 2026 17:27:50 +0100 (CET)") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "Authentication-Results", "mx1.example.net; dkim=pass (2048-bit key; unprotected) header.d=google.com header.i=@google.com header.b=NqOYJXqr") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "Received", "from mail2.example.net (unknown [10.25.0.1]) by mail1.example.net (Postfix) with ESMTPS id AEA20895FA for <user@example.com>; Thu, 26 Nov 2026 16:27:50 +0000 (UTC)") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "Received", "from mail1.example.net (unknown [10.2.0.140]) by mx2.example.net (Postfix) with ESMTP id 48204109E7 for <postmaster@example.net>; Thu, 26 Nov 2026 17:27:50 +0100 (CET)") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "Authentication-Results", "mx2.example.net; dkim=pass (2048-bit key; unprotected) header.d=google.com header.i=@google.com header.b=NqOYJXqr") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "Received", "from mail-oo1-f72.google.com (mail-oo1-f72.google.com [209.85.161.72]) by mail1.example.net (Postfix) with ESMTPS id 3F81D895F9 for <postmaster@example.net>; Thu, 26 Nov 2026 16:27:50 +0000 (UTC)") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "Received", "by mail-oo1-f72.google.com with SMTP id 006d021491bc7-71ad455a8c1so3578747eaf.2 for <postmaster@example.net>; Thu, 26 Nov 2026 08:27:50 -0800 (PST)") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "DKIM-Signature", "v=1; a=rsa-sha256; c=relaxed/relaxed; d=google.com; s=20260707; t=1795710462; x=1796315262; darn=example.net; h=content-type:to:from:subject:message-id:tls-report-submitter :tls-report-domain:date:mime-version:from:to:cc:subject:date :message-id:reply-to:content-type; bh=1OhQEvZNO2oQ7e6PzdT9FEpL8iOqN2aUE9CRn3o9YmI=; b=NqOYJXqrs43aGf1XSsQ2m+LwtsINvUd9kSQpNxudx4JjjIqJKbdpgymMxAbXDWonr8 sCe/ZeMIAYeFTtHoOcyE8GG20CCH+xYsdcG+8lTjjomVDWIs8GVbLvkqS8FLHqOZUixN EtDs3FhbwQhiuC7gU7hoW4qvaFifjJQ6YEc4fOGHTT0TQ2kFPL3Hx6mgg2o+z+OU2knb 9mYlCW78PFCpDLS6KGuyJcyeTmrGAqRHe8EpmLuP03Qi7UcMrqVxrlbyCDdp8UNrk46h Eg7ornyLN0LT8O0/PfRaXqL99+1GMDuGOZMRqisCZbAeGswpYrgcpZwK+PaSPz593saC GkVA==") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "X-Google-DKIM-Signature", "v=1; a=rsa-sha256; c=relaxed/relaxed; d=1e100.net; s=20260707; t=1795710462; x=1796315262; h=content-type:to:from:subject:message-id:tls-report-submitter :tls-report-domain:date:mime-version:x-gm-message-state:from:to:cc :subject:date:message-id:reply-to:content-type; bh=1OhQEvZNO2oQ7e6PzdT9FEpL8iOqN2aUE9CRn3o9YmI=; b=kAw8+eQrKGk1c0vg3hl/U39+jR0VNPn78RXIlhCj9UQjxYviUkOGvvIr3emy4DihLt jgd7NMRVx87jVjijpYoIoC7yYpkVRoR398DwZQUcqe0Ka3vaw/Xq8Vw1MnRytUbi2LLp oA/d6fSMqVT+J5ICwNx3f79g/Y+BNvOkwjinpOYKYi1xZjZcsVMetWsU0qp+bAhPGC43 ef6TRlw848IDUizdWVHMvJWYMRo82f79NBifN0/ge4/fG8SnBk8BibX4SiBJMMU9UxrE 9N60bHg+pyWdBhLU4KL9AcMX0KRu/X9QBL3NIdhtONQCo3OaQZdw8bFrI+xtyDzEIgVB fKUw==") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "X-Gm-Message-State", "APuU4Z+jsyA/7tWWrZLKt+Mu9QzRSddKkvxl5cKJmWUDRrploFrcGKQp MCmik1npiibWGRJ/tIisaYJol5T/xh3d93gbGpStv79YLj5fGdAeLY3cJ+Jt/IfBH8uyH6Jk7wg WKzRVOvr3webX/LqHQMG4Ayln3hM+PHqYVFVxlvn453ayK8pybNq4+glqlNrvH7SjHFLnLg==") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "MIME-Version", "1.0") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "X-Received", "by 2002:a05:6820:807:b0:71b:7d6f:d400 with SMTP id 006d021491bc7-71b7d6fe3f2mr3882443eaf.22.1795710462519; Thu, 26 Nov 2026 08:27:42 -0800 (PST)") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "Date", "Thu, 26 Nov 2026 08:27:42 -0800") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "TLS-Report-Domain", "example.net") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "TLS-Report-Submitter", "google.com") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "Message-ID", "<6b085dfe.00000000.8a703.bcf8tls@google.com>") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "Subject", "Report Domain: example.net Submitter: google.com Report-ID: <2026.11.25T00.00.00Z+example.net@google.com>") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "From", "noreply-smtp-tls-reporting@google.com") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "To", "postmaster@example.net") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "Content-Type", "multipart/report; boundary=\"0000000000003cf1ef0661306ce6\"; report-type=tlsrpt") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "X-Spam-Status", "No, score=-6.3 required=5.0 tests=DKIM_SIGNED,DKIM_VALID, DKIM_VALID_AU,RCVD_IN_MSPIKE_H3,RCVD_IN_MSPIKE_WL,RDNS_NONE, SPF_HELO_FAIL,USER_IN_DEF_DKIM_WL autolearn=no autolearn_force=no version=4.0.2") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.header(conn, "X-Spam-Checker-Version", "SpamAssassin 4.0.2 (2025-08-27) on mx1.example.net") == nil)
assert(mt.getreply(conn) == SMFIR_CONTINUE)
assert(mt.bodystring(conn, [=[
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
]=]) == nil)
assert(mt.eom(conn) == nil)
assert(mt.getreply(conn) == SMFIR_DISCARD)

assert(mt.disconnect(conn) == nil)
