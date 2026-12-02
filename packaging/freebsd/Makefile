PORTNAME=			milter-tls-report
DISTVERSION=		1.0.0
CATEGORIES=			mail
MASTER_SITES=		GH

MAINTAINER=			public@fzwte.net
COMMENT=			Milter to discard passing TLS reports
WWW=				https://github.com/ZeWaren/tls-report-milter

LICENSE=			MIT

LIB_DEPENDS=		libmilter.so:mail/libmilter

USES=				cargo ssl
USE_GITHUB=			yes
GH_ACCOUNT=			ZeWaren
GH_PROJECT=			tls-report-milter
GH_TAGNAME=			1.0.0
MAKE_ENV+=			PKG_CONFIG_PATH=.

USE_RC_SUBR=		${PORTNAME}

post-install:
	${MKDIR} ${STAGEDIR}/var/run/milter-tls-report

.include <bsd.port.mk>
