#!/bin/bash
# harness.sh [LIBDIR] -- run kdesktop, with libtdeinit_kdesktop.so from LIBDIR
# if one is given, on an Xvfb of 3440x1440 with a photograph for a background.
# Say what it keeps in memory once the background is drawn and tidied up after
# (30 seconds after the start), and again after the background has changed.
# It exits 0 when it is below 25 MB both times; drawing takes some 60.
#
# Everything runs in private user, mount and PID namespaces with its own /tmp
# and HOME, so it all ends with this script. No loop is unbounded.
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
if [ -z "${KDESKTOP_IN_NS:-}" ]; then
	exec unshare -r -m --pid --fork --kill-child --mount-proc \
		env KDESKTOP_IN_NS=1 bash "$0" "$@"
fi
rm -rf "$HERE/out/lib" "$HERE/out/log"; mkdir -p "$HERE/out/lib" "$HERE/out/log"
[ $# = 0 ] || cp "$1/libtdeinit_kdesktop.so" "$HERE/out/lib/" || exit 2
mount --bind "$HERE/out/lib" /mnt && mount --bind "$HERE/out/log" /media && mount -t tmpfs tmpfs /tmp || exit 2
mkdir -p /tmp/home/.trinity/share/config
export HOME=/tmp/home TDEHOME=/tmp/home/.trinity DISPLAY=:76 PATH=/opt/trinity/bin:$PATH
unset DBUS_SESSION_BUS_ADDRESS SESSION_MANAGER
convert -size 1920x1200 plasma:navy-orange /tmp/one.jpg
convert -size 1920x1200 plasma:green-white /tmp/two.jpg
cat > $TDEHOME/share/config/kdesktoprc <<'C'
[Desktop0]
BackgroundMode=Flat
MultiWallpaperMode=NoMulti
Wallpaper=/tmp/one.jpg
WallpaperMode=Scaled
C
Xvfb :76 -noreset -screen 0 3440x1440x24 > /tmp/xvfb.log 2>&1 &
for _ in $(seq 20); do xdpyinfo > /dev/null 2>&1 && break; sleep 0.5; done
dcopserver --nofork --nosid > /media/dcop.log 2>&1 &
sleep 2
tdeinit > /media/tdeinit.log 2>&1; sleep 3
LD_LIBRARY_PATH=/mnt:/opt/trinity/lib kdesktop --nofork > /media/kdesktop.log 2>&1 &
sleep 20
pid=$(pgrep -x kdesktop | head -1)
[ -n "$pid" ] || { cat /media/kdesktop.log; echo "kdesktop did not start"; exit 2; }
grep -o '/[^ ]*libtdeinit_kdesktop.so' /proc/$pid/maps | sort -u | sed 's/^/  loaded: /'
kept() { awk '/RssAnon|VmSwap/ {s += $2} END {print s}' /proc/$pid/status; }
sleep 25
import -window root -resize 25% /media/one.png
first=$(kept)
dcop kdesktop KBackgroundIface setWallpaper /tmp/two.jpg 6
sleep 20
import -window root -resize 25% /media/two.png
second=$(kept)
[ -n "$second" ] || { echo "kdesktop stopped"; exit 2; }
[ "$(cksum < /media/one.png)" != "$(cksum < /media/two.png)" ] || { echo "the background did not change"; exit 2; }
echo "  kept after the first background: $first KB, after the second: $second KB"
[ "$first" -lt 25000 ] && [ "$second" -lt 25000 ]
