# `make deb` builds lisa-trinity from Trinity's own source package of the
# version below with our fix; see ../trinity.mk. Nothing asks for lisa at an
# exact version, so it is built alone, and cmake builds only its directory.
SOURCE   = tdenetwork-trinity
BINARY   = lisa-trinity
UPSTREAM = 14.2.0~pre268-0debian13.0.0+13
VIBES    = 1
DATE     = Thu, 17 Dec 2026 23:30:00 +0100
PATCHES  = $(sort $(wildcard ../../patch/tdenetwork/fix-lisa-detach-stdio/*.patch))
# The last line is there because cdbs installs a lone package straight into
# place, while this one's .install file expects debian/tmp.
RULES    = -e 's/-DBUILD_ALL="ON"/-DBUILD_LANBROWSING="ON" -DBUILD_DOC="ON"/' \
           -e '/-DBUILD_KOPETE_PROTOCOL_ALL/d' -e 's/-DBUILD_KOPETE_PLUGIN_ALL="ON"/-DBUILD_KOPETE="OFF"/' \
           -e 's/-DWITH_ALL_OPTIONS="ON"/-DWITH_ALL_OPTIONS="OFF"/' -e '/^DEB_DH_STRIP_ARGS/d' \
           -e '2i DEB_DESTDIR = $$(CURDIR)/debian/tmp'

include ../trinity.mk
