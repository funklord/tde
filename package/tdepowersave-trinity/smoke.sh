#!/bin/bash
# smoke.sh -- start the tdepowersave of out/deb, without installing it, on an
# Xvfb with a private home and DCOP, and open its settings. The system bus is
# hidden, so it can neither suspend nor inhibit anything here. It lives in
# namespaces of its own, which end with it. `make deb` first.
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
OUT=$HERE/out
if [ -z "${SMOKE_IN_NS:-}" ]; then
	mkdir -p "$OUT/run"
	dpkg-deb -x "$OUT"/deb/tdepowersave-trinity_*.deb "$OUT/run" || exit 1
	exec timeout 60 unshare -r -m --pid --fork --kill-child --mount-proc bash -c "
		mount -t tmpfs tmpfs /tmp &&
		mount -t overlay overlay -o 'lowerdir=$OUT/run/opt/trinity:/opt/trinity' /opt/trinity &&
		{ [ ! -e /run/dbus/system_bus_socket ] || mount --bind /dev/null /run/dbus/system_bus_socket; } &&
		exec env -u XDG_SESSION_ID -u DISPLAY -u SESSION_MANAGER -u DBUS_SESSION_BUS_ADDRESS \
			SMOKE_IN_NS=1 bash '$0'"
fi
export HOME=/tmp/home TDEHOME=/tmp/home/tde DISPLAY=:7 PATH=/opt/trinity/bin:$PATH
export LD_LIBRARY_PATH=/opt/trinity/lib
mkdir -p $HOME
Xvfb $DISPLAY -screen 0 900x700x24 -nolisten tcp > /tmp/x.log 2>&1 &
sleep 2
dcopserver --nofork --nosid > /tmp/dcop.log 2>&1 &
sleep 1
dbus-run-session -- tdepowersave --nofork > /tmp/t.log 2>&1 &
failed=1
for n in $(seq 1 40); do
	scheme=$(timeout 3 dcop tdepowersave tdepowersaveIface currentScheme 2> /dev/null)
	[ -n "$scheme" ] && { failed=0; break; }
	sleep 0.5
done
echo "scheme: ${scheme:-none}"
# Or it is the installed program that was tried.
lib=$(awk '/libtdeinit_tdepowersave/ { print $6; exit }' "/proc/$(pgrep -x tdepowersave)/maps")
cmp -s "$lib" "$OUT/run$lib" || { echo "not the package's: $lib"; failed=1; }
[ "$(timeout 5 dcop tdepowersave tdepowersaveIface openConfigureDialog)" = true ] || failed=1
sleep 3
import -window root "$OUT/smoke.png"
pgrep -x tdepowersave > /dev/null || { echo "it has ended"; failed=1; }
[ $failed = 0 ] && echo "ok" || { echo FAIL; tail -5 /tmp/t.log; }
exit $failed
