# `make deb` builds tdepowersave-trinity from Trinity's own source package of
# the version below with the lid series on top; see ../trinity.mk.
SOURCE   = tdepowersave-trinity
BINARY   = tdepowersave-trinity
UPSTREAM = 14.2.0~pre94-0debian13.0.0+6
VIBES    = 1
DATE     = Thu, 17 Dec 2026 21:00:00 +0100
PATCHES  = $(sort $(wildcard ../../patch/tdepowersave/feat-lid-panel-off/*.patch))

include ../trinity.mk
