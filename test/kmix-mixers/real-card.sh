#!/bin/bash
# real-card.sh -- the kmix installed here, against the kernel's own sound
# cards: snd-dummy is loaded, gets a control without a switch, and is
# unplugged and plugged in again through sysfs. snd-dummy makes no sound.
# The other cards are only read, and it fails if any of their controls has
# changed at the end. Needs sudo for the module and sysfs, and Xvfb; run it
# on a test machine, where no kmix of a user's is running.
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
pgrep -x kmix > /dev/null && { echo "a kmix is running here" >&2; exit 2; }
[ -d /sys/module/snd_dummy ] && { echo "snd-dummy is loaded already" >&2; exit 2; }
R=$(mktemp -d /tmp/kmix-real.XXXXXX)
export HOME=$R TDEHOME=$R/tdehome DISPLAY=:17 PATH=/opt/trinity/bin:$PATH
export LD_LIBRARY_PATH=/opt/trinity/lib:${LD_LIBRARY_PATH:-}
unset SESSION_MANAGER DBUS_SESSION_BUS_ADDRESS
failed=0 pids=
finish() {
	exec 9>&-
	[ -n "$pids" ] && kill $pids 2> /dev/null
	sleep 1
	[ -d /sys/module/snd_dummy ] && sudo -n /sbin/rmmod snd-dummy
	rm -rf "$R"
}
trap finish EXIT
trap 'exit 1' INT TERM
is() {
	local name=$1 want=$2 got= n=0; shift 2
	while [ $n -lt 48 ]; do
		got=$("$@" 2>/dev/null)
		[ "$got" = "$want" ] && { echo "ok    $name"; return; }
		n=$((n + 1)); sleep 0.25
	done
	echo "FAIL  $name: '$got', not '$want'"; failed=$((failed + 1))
}
kdcop() { timeout 5 dcop kmix "$@"; }
others() { for c in /proc/asound/card[0-9]*; do
	[ "$(cat $c/id)" = Dummy ] || amixer -c "${c##*card}" contents; done | sha256sum; }
controls() { local n=0; while [ "$(kdcop Mixer$1 isAvailableDevice $n)" = true ]; do n=$((n + 1)); done; echo $n; }
objects() { kdcop | grep -c "^$1\$"; }
alive() { kill -0 $KMIX 2>/dev/null && echo yes || echo no; }
raw() { amixer -c Dummy cget "name='Soft Playback Volume'" | sed -n 's/^  : values=//p'; }

before=$(others)
Xvfb $DISPLAY -screen 0 900x500x24 -nolisten tcp > /dev/null 2>&1 & pids="$pids $!"
sleep 2
dcopserver --nofork --nosid > /dev/null 2>&1 & pids="$pids $!"
sleep 1
kmix --nofork > "$R/log" 2>&1 & KMIX=$!; pids="$pids $KMIX"
is "kmix runs" 1 objects kmix
echo "      cards here: $(tr -s '\n ' ' ' < /proc/asound/cards)"

sudo -n /sbin/modprobe snd-dummy || exit 1
sleep 0.5
N=$(readlink /proc/asound/Dummy); N=${N#card}
is "a real card shows when it comes" Dummy kdcop "Mixer$N" mixerName
had=$(controls "$N")
mkfifo "$R/hold"
"$HERE/out/user_control" Dummy "Soft Playback Volume" < "$R/hold" & pids="$pids $!"
exec 9> "$R/hold"
is "so does a control added to it" $((had + 1)) controls "$N"
soft=$(amixer -c Dummy scontrols | grep -n "'Soft'" | cut -d: -f1); soft=$((soft - 1))
is "it has its level" 80 kdcop "Mixer$N" volume $soft
kdcop "Mixer$N" toggleMute $soft
is "mute silences it" 0,0 raw
is "and shows" true kdcop "Mixer$N" mute $soft
kdcop "Mixer$N" toggleMute $soft
is "unmute brings it back" 204,204 raw
exec 9>&-
is "the control goes when it is removed" "$had" controls "$N"

echo snd_dummy.0 | sudo -n tee /sys/bus/platform/drivers/snd_dummy/unbind > /dev/null
is "the card goes when it is unplugged" 0 objects "Mixer$N"
is "kmix still runs" yes alive
echo snd_dummy.0 | sudo -n tee /sys/bus/platform/drivers/snd_dummy/bind > /dev/null
is "and shows when it is back" Dummy kdcop "Mixer$N" mixerName
kdcop MainApplication-Interface quit
is "kmix quits" no alive
[ "$(others)" = "$before" ] && echo "ok    no other card was changed" \
	|| { echo "FAIL  another card was changed"; failed=$((failed + 1)); }
echo "$failed failed"
exit $failed
