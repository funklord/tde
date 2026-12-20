# `make deb` builds the packages of tdebase that our fixes are in, from
# Trinity's own source package of the version below; see ../trinity.mk. It
# takes a good while.
#
#   kcontrol               the Displays module can mirror
#   kdesktop               the locker's FIFOs, its resize loop, and the memory
#                          a background takes
#   konqueror              folders open in the file manager
#   libkonq4               X Direct Save drops
#   tdebase-tdeio-plugins  sftp keeps modification times; kded logs less
#   tdm                    the session class
#   twin                   the size of the shadow cache
#   kicker                 no request to a window that is gone
#
#   tdebase-trinity-bin    tdekbdledsync reads its events
#
# kfind has no fix, but konqueror needs it at exactly its own version, as
# kdesktop and tdm need tdebase-trinity-bin.
SOURCE   = tdebase-trinity
BINARY   = kcontrol-trinity kdesktop-trinity konqueror-trinity libkonq4-trinity \
           tdebase-tdeio-plugins-trinity tdm-trinity tdebase-trinity-bin kfind-trinity \
           twin-trinity kicker-trinity
UPSTREAM = 14.2.0~pre1139-0debian13.0.0+39
VIBES    = 2
DATE     = Sun, 20 Dec 2026 18:45:00 +0100
PATCHES  = $(foreach s,fix-lock-fifo-per-user fix-lock-resize-retry fix-tdm-session-class \
             fix-directory-mime-default fix-sftp-mtime feat-konqueror-xds \
             feat-displayconfig-mirror fix-twin-shadow-cache-size \
             fix-tdekbdledsync-event-queue fix-kicker-icon-geometry-gone \
             fix-systemdirnotify-log-noise fix-kdesktop-trim-after-render, \
             $(sort $(wildcard ../../patch/tdebase/$(s)/*.patch)))
NEW_FILES = konqueror-trinity:/opt/trinity/share/applications/tde-mimeapps.list
ALL_NEEDS = yes
RULES    = -e '/^DEB_DH_STRIP_ARGS/d'

include ../trinity.mk
