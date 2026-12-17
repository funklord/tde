# `make deb` builds the packages of tdebase that our fixes are in, from
# Trinity's own source package of the version below; see ../trinity.mk. It
# takes a good while.
#
#   kcontrol               the Displays module can mirror
#   kdesktop               the locker's FIFOs, and its resize loop
#   konqueror              folders open in the file manager
#   libkonq4               X Direct Save drops
#   tdebase-tdeio-plugins  sftp keeps modification times
#   tdm                    the session class
#
# tdebase-trinity-bin and kfind have no fix. kdesktop, tdm and konqueror need
# them at exactly their own version, so they come along.
SOURCE   = tdebase-trinity
BINARY   = kcontrol-trinity kdesktop-trinity konqueror-trinity libkonq4-trinity \
           tdebase-tdeio-plugins-trinity tdm-trinity tdebase-trinity-bin kfind-trinity
UPSTREAM = 14.2.0~pre1139-0debian13.0.0+39
VIBES    = 1
DATE     = Thu, 17 Dec 2026 23:00:00 +0100
PATCHES  = $(foreach s,fix-lock-fifo-per-user fix-lock-resize-retry fix-tdm-session-class \
             fix-directory-mime-default fix-sftp-mtime feat-konqueror-xds \
             feat-displayconfig-mirror, \
             $(sort $(wildcard ../../patch/tdebase/$(s)/*.patch)))
NEW_FILES = konqueror-trinity:/opt/trinity/share/applications/tde-mimeapps.list
ALL_NEEDS = yes
RULES    = -e '/^DEB_DH_STRIP_ARGS/d'

include ../trinity.mk
