# `make deb` builds kmix-trinity from Trinity's own source package of the
# version below with our patches on top, into out/deb/; see ../trinity.mk.
# Their other packages only ask for kmix-trinity at a version or later, so it
# is built alone: debian/control is cut down to it and cmake builds nothing
# else.
SOURCE   = tdemultimedia-trinity
BINARY   = kmix-trinity
UPSTREAM = 14.2.0~pre197-0debian13.0.0+10
VIBES    = 1
DATE     = Thu, 17 Dec 2026 20:00:00 +0100
PATCHES  = $(foreach s,feat-kmix-refresh feat-kmix-soft-mute fix-kmix-master-setting, \
             $(sort $(wildcard ../../patch/tdemultimedia/$(s)/*.patch)))
# The last line is there because cdbs installs a lone package straight into
# place, while this one's .install file expects debian/tmp.
RULES    = -e 's/-DBUILD_ALL="ON"/-DBUILD_KMIX="ON" -DBUILD_DOC="ON"/' \
           -e 's/-DWITH_ALL_OPTIONS="ON"/-DWITH_ALSA="ON"/' -e '/^DEB_DH_STRIP_ARGS/d' \
           -e '/^install\/tdemultimedia-kappfinder/,$$d' \
           -e '2i DEB_DESTDIR = $$(CURDIR)/debian/tmp'

include ../trinity.mk
