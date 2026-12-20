# `make deb` builds libtqt3-mt, TDE's toolkit library, from Trinity's own
# source package of the version below with our tqt fixes; see ../trinity.mk.
#
#   libqxim.so   the X input method is closed when it is done with
#
# libtqt3-mt-data has no fix. libtqt3-mt needs it at exactly its own version.
SOURCE   = tqt
BINARY   = libtqt3-mt-data libtqt3-mt
UPSTREAM = 14.2.0~pre350-0debian13.0.0+3
VIBES    = 1
DATE     = Sun, 20 Dec 2026 19:00:00 +0100
PATCHES  = $(sort $(wildcard ../../patch/tqt/fix-xim-close-on-last-context/*.patch))
ALL_NEEDS = yes
WHOLE    = yes
# Trinity's rules compile with one job whatever DEB_BUILD_OPTIONS says.
RULES    = -e 's/^\t$$(MAKE) sub-src sub-plugins sub-tools$$/\t$$(MAKE) -j12 sub-src\n\t$$(MAKE) -j12 sub-plugins\n\t$$(MAKE) -j12 sub-tools/'

include ../trinity.mk
