#!/bin/bash
# harness.sh [LIBDIR...] -- run twin and kicker on an Xvfb of their own, with
# libraries from each LIBDIR ahead of the installed ones, let sixteen windows
# come and go in four ways, and count the X errors each program printed.
# It exits 0 when there were none.
# With the installed libraries of 2026-12 there are twelve, from kicker, which
# is what says that a count of none means something.
#
# Everything runs in private user, mount and PID namespaces with its own /tmp
# and HOME, so it all ends with this script. No loop is unbounded.
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
if [ -z "${KICKER_IN_NS:-}" ]; then
	exec unshare -r -m --pid --fork --kill-child --mount-proc \
		env KICKER_IN_NS=1 bash "$0" "$@"
fi
L=/mnt:/opt/trinity/lib
rm -rf "$HERE/out/lib" "$HERE/out/log"; mkdir -p "$HERE/out/lib" "$HERE/out/log"
for d in "$@"; do cp -a "$d"/*.so* "$HERE/out/lib/" || exit 2; done
mount --bind "$HERE/out/lib" /mnt && mount --bind "$HERE/out/log" /media && mount -t tmpfs tmpfs /tmp || exit 2
mkdir -p /tmp/home
export HOME=/tmp/home TDEHOME=/tmp/home/.trinity DISPLAY=:79 PATH=/opt/trinity/bin:$PATH
unset DBUS_SESSION_BUS_ADDRESS SESSION_MANAGER
Xvfb :79 -noreset -screen 0 1600x1000x24 > /tmp/xvfb.log 2>&1 &
for _ in $(seq 20); do xdpyinfo > /dev/null 2>&1 && break; sleep 0.5; done
dcopserver --nofork --nosid > /media/dcop.log 2>&1 &
sleep 2
tdeinit > /media/tdeinit.log 2>&1; sleep 3
LD_LIBRARY_PATH=$L twin > /media/twin.log 2>&1 &
sleep 3
LD_LIBRARY_PATH=$L kicker > /media/kicker.log 2>&1 &
sleep 15
pid=$(pgrep -n kicker) || { echo "kicker did not start"; exit 2; }
grep -o '/[^ ]*lib\(taskbar\|taskmanager\|tdecore\)\.so[^ ]*' /proc/$pid/maps | sort -u | sed 's/^/  loaded: /'
open() { for i in 1 2 3 4; do xmessage -name w$i -geometry 400x300+$((i * 100))+100 "$1" & done; sleep 3; }
open "killed, as a program that crashes"; import -window root /media/open.png; pkill -9 xmessage; sleep 2
open "asked to end"; pkill xmessage; sleep 2
open "closed by the window manager"; for w in $(xdotool search --onlyvisible --class xmessage); do xdotool windowclose $w; done; sleep 2
for i in 1 2 3 4; do timeout 0.1 xmessage "gone at once" & done; sleep 3
# A window that only leaves the taskbar is still there, and its icon geometry
# has to go.
xmessage -name stays -geometry 400x300+100+100 "stays" &
sleep 3
w=$(xdotool search --onlyvisible --classname '^stays$' | tail -1)
geometry() { xprop -id $w _NET_WM_ICON_GEOMETRY; }
shown=$(geometry); xprop -id $w -f _NET_WM_STATE 32a -set _NET_WM_STATE _NET_WM_STATE_SKIP_TASKBAR; sleep 2; hidden=$(geometry)
echo "  in the taskbar: $shown; out of it: $hidden"
case $shown in *=*) ;; *) exit 2 ;; esac
case $hidden in *=*) exit 1 ;; esac
for f in twin kicker tdeinit; do
	echo "  $f: $(grep -c BadWindow /media/$f.log) BadWindow, by opcode: $(grep -A1 BadWindow /media/$f.log | grep -o 'opcode:.*' | sort | uniq -c | tr -s '\n ' ' ')"
done
[ "$(cat /media/*.log | grep -c BadWindow)" = 0 ]
