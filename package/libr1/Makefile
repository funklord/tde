# `make deb` builds libr1 from Trinity's own source package of the version
# below with our fix; see ../trinity.mk. tdelfeditor uses it on every TDE
# program as it is built, so what a fixed libr1 changes is the packages built
# with it, not the ones installed.
SOURCE   = libr
BINARY   = libr1
UPSTREAM = 14.2.0~pre14-0debian13.0.0+11
VIBES    = 1
DATE     = Thu, 17 Dec 2026 22:30:00 +0100
PATCHES  = $(sort $(wildcard ../../patch/libr/fix-keep-relro-and-symbols/*.patch))
ALL_NEEDS = yes
# cdbs installs a lone package straight into place, while this one's
# .install file expects debian/tmp.
RULES    = -e '2i DEB_DESTDIR = $$(CURDIR)/debian/tmp'

include ../trinity.mk
