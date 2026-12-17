# `make deb` builds tdelibs14-trinity, TDE's core libraries, from Trinity's
# own source package of the version below with our tdelibs fixes; see
# ../trinity.mk. It takes some minutes.
SOURCE   = tdelibs-trinity
BINARY   = tdelibs14-trinity
UPSTREAM = 14.2.0~pre456-0debian13.0.0+41
VIBES    = 1
DATE     = Thu, 17 Dec 2026 22:00:00 +0100
PATCHES  = $(foreach s,fix-formfactor-dmi-chassis fix-hotplug-rule-all-conditions \
             fix-display-profile-output-bounds fix-randr-primary-output \
             fix-dcop-rejected-keeps-tdeinit, \
             $(sort $(wildcard ../../patch/tdelibs/$(s)/*.patch)))
ALL_NEEDS = yes
# The last line is there because cdbs installs a lone package straight into
# place, while this one's .install file expects debian/tmp.
RULES    = -e '/^DEB_DH_STRIP_ARGS/d' -e '2i DEB_DESTDIR = $$(CURDIR)/debian/tmp'

include ../trinity.mk
