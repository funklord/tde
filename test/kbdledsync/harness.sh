#!/bin/bash
# harness.sh PROGRAM -- run a tdekbdledsync on an Xvfb of its own, press Shift
# many times, and say how much its heap grew. It exits 0 when the
# heap stayed as it was.
#
# Everything runs in private user, mount and PID namespaces with its own /tmp
# and /run/lock, so it all ends with this script. The presses are one xdotool
# call; the only loop waits ten seconds at most for the X server.
set -u
PROGRAM=$(realpath "$1")
HERE=$(cd "$(dirname "$0")" && pwd)
if [ -z "${LEDS_IN_NS:-}" ]; then
	exec unshare -r -m --pid --fork --kill-child --mount-proc \
		env LEDS_IN_NS=1 bash "$0" "$PROGRAM"
fi
# Read the programs before /tmp goes, since either may be under it.
exec 8< "$PROGRAM" 9< "$HERE/out/fake_console.so"
mount -t tmpfs tmpfs /tmp && mount -t tmpfs tmpfs /run/lock || exit 2
cat <&8 > /tmp/tdekbdledsync; cat <&9 > /tmp/fake_console.so
chmod 755 /tmp/tdekbdledsync
Xvfb :77 > /tmp/xvfb.log 2>&1 &
export DISPLAY=:77
for _ in $(seq 20); do xdpyinfo > /dev/null 2>&1 && break; sleep 0.5; done
xprop -root -f XFree86_VT 32c -set XFree86_VT 7
LD_PRELOAD=/tmp/fake_console.so /tmp/tdekbdledsync > /tmp/led.log 2>&1 &
pid=$!
heap() { awk '/VmData/ {print $2}' /proc/$pid/status; }
sleep 2
[ -n "$(heap)" ] || { cat /tmp/led.log; echo "it did not start"; exit 2; }
# The first lot is warming up: what arrives between two polls is queued, and
# the heap keeps the room that took.
press() { xdotool key --delay 0 $(yes shift | head -20000); sleep 2; }
press
before=$(heap)
press; press; press
after=$(heap)
[ -n "$after" ] || { echo "it stopped"; exit 2; }
grep -q 'Syncing keyboard: (fake)' /tmp/led.log || { echo "no keyboard seen"; exit 2; }
echo "heap $before KB, and $after KB after 60000 more presses of Shift"
[ $((after - before)) -lt 256 ]
