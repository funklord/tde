#!/bin/bash
# harness.sh LIBDIR OUT -- run twin, with libtdeinit_twin.so from LIBDIR, on an
# Xvfb of its own with window shadows on. It opens six windows, moves the focus
# through them twice so that each shadow is drawn from the cache as well, and
# moves and shades one. It writes OUT/*.png and prints how much data twin holds.
#
# Everything runs in private user, mount and PID namespaces with its own /tmp
# and HOME, so it all ends with this script. No loop is unbounded.
set -u
LIBDIR=$(realpath "$1"); mkdir -p "$2"; OUT=$(realpath "$2")
if [ -z "${TWIN_IN_NS:-}" ]; then
	exec unshare -r -m --pid --fork --kill-child --mount-proc \
		env TWIN_IN_NS=1 bash "$0" "$LIBDIR" "$OUT"
fi
mkdir -p "$OUT/lib" "$OUT/tmp" && cp "$LIBDIR/libtdeinit_twin.so" "$OUT/lib/" || exit 2
mount --bind "$OUT/lib" /mnt && mount --bind "$OUT" /media && mount -t tmpfs tmpfs /tmp || exit 2
mkdir -p /tmp/home/.trinity/share/config
export HOME=/tmp/home TDEHOME=/tmp/home/.trinity DISPLAY=:78 PATH=/opt/trinity/bin:$PATH
unset DBUS_SESSION_BUS_ADDRESS SESSION_MANAGER
cat > $TDEHOME/share/config/twinrc <<'C'
[Style]
ShadowEnabled=true
ShadowColour=0,0,0
ShadowOpacity=0.7
ShadowThickness=10
ShadowXOffset=0
ShadowYOffset=10
InactiveShadowEnabled=true
InactiveShadowColour=0,0,0
InactiveShadowOpacity=0.4
InactiveShadowThickness=5
InactiveShadowXOffset=0
InactiveShadowYOffset=5
C
Xvfb :78 -screen 0 2000x1300x24 -noreset > /tmp/xvfb.log 2>&1 &
for _ in $(seq 20); do xdpyinfo > /dev/null 2>&1 && break; sleep 0.5; done
xsetroot -solid '#8090c0'
dcopserver --nofork --nosid > /tmp/dcop.log 2>&1 &
sleep 2
LD_LIBRARY_PATH=/mnt:/opt/trinity/lib /opt/trinity/bin/twin > /tmp/twin.log 2>&1 &
sleep 5
pid=$(pgrep -nx twin) || { cat /tmp/twin.log; echo "twin did not start"; exit 2; }
grep -q ' /.*libtdeinit_twin.so' /proc/$pid/maps || { echo "not the library under test"; exit 2; }
grep -o '/[^ ]*libtdeinit_twin.so' /proc/$pid/maps | sort -u
empty=$(awk '/VmData/ {print $2}' /proc/$pid/status)
ids=
for i in 0 1 2 3 4 5; do
	xmessage -name w$i -geometry 1200x700+$((40 + i * 130))+$((40 + i * 90)) "window $i" &
	sleep 1
done
ids=$(for i in 0 1 2 3 4 5; do xdotool search --onlyvisible --classname "^w$i\$" | tail -1; done)
[ "$(echo $ids | wc -w)" = 6 ] || { echo "windows missing: $ids"; exit 2; }
shot() { sleep 2; import -window root "/media/$1.png"; convert "/media/$1.png" -depth 8 "rgb:/media/$1.rgb"; }
shot open
for _ in 1 2; do for id in $ids; do xdotool windowactivate $id; sleep 0.6; done; done
shot focused
# A shadow has to be there for two screenshots of it to mean anything: more
# shades of the background than the one xsetroot gave it.
shades=$(convert /media/focused.png -crop 100x30+1600+1230 -unique-colors txt: | grep -c '^[0-9]')
[ "$shades" -gt 8 ] || { echo "no shadow drawn ($shades colours below the window)"; exit 2; }
set -- $ids
xdotool windowactivate $3; sleep 1
xdotool windowmove $3 500 300
shot moved
xdotool windowsize $3 600 400
shot resized
echo "$shades colours below the focused window; twin holds $(($(awk '/VmData/ {print $2}' /proc/$pid/status) - empty)) KB more with six windows than with none"
