#!/bin/bash
# harness.sh KMIXDIR -- run the kmix built in KMIXDIR against sound cards
# made of text files (fake_card.c) and check that controls and cards that
# come and go are followed and that a control without a switch can be muted.
# Exits with the number of checks that failed.
#
# It re-executes itself in user, mount and PID namespaces, mapped back to
# the calling user. /tmp is private, and /dev/snd, /dev/mixer and the system
# bus are hidden: no real card can be opened, so none can be changed or
# heard. The display is an Xvfb of its own and so is the DCOP server.
# Every process dies with this script, and every wait is counted.
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
OUT=$HERE/out
if [ -z "${KMIX_IN_NS:-}" ]; then
	KMIXDIR=$(cd "$1" && pwd) || exit 99
	mkdir -p "$OUT/empty"
	exec timeout "${LIMIT:-180}" unshare -r -m --pid --fork --kill-child --mount-proc bash -c "
		mount -t tmpfs tmpfs /tmp &&
		mount --bind '$OUT/empty' /dev/snd &&
		{ [ ! -e /dev/mixer ] || mount --bind /dev/null /dev/mixer; } &&
		{ [ ! -e /run/dbus/system_bus_socket ] || mount --bind /dev/null /run/dbus/system_bus_socket; } &&
		exec unshare --user --map-user=$(id -u) --map-group=$(id -g) \
			env -u XDG_SESSION_ID -u DISPLAY -u SESSION_MANAGER -u DBUS_SESSION_BUS_ADDRESS \
			KMIX_IN_NS=1 bash '$0' '$KMIXDIR'"
fi
KMIXDIR=$1
R=/tmp/run
mkdir -p $R/cards $R/home
export HOME=$R/home TDEHOME=$R/tdehome DISPLAY=:7 PATH=/opt/trinity/bin:$PATH
export LD_LIBRARY_PATH=$KMIXDIR:/opt/trinity/lib
export FAKE_CARDS=$R/cards FAKE_LIB=$OUT/fake_card.so ALSA_CONFIG_PATH=$HERE/asound.conf
CONFIG=$TDEHOME/share/config
mkdir -p "$CONFIG"
failed=0

ok() { echo "ok    $1"; }
bad() { echo "FAIL  $1"; failed=$((failed + 1)); }
# is NAME WANT COMMAND... -- wait up to 8 s for COMMAND to print WANT.
is() {
	local name=$1 want=$2 got= n=0; shift 2
	while [ $n -lt 32 ]; do
		got=$("$@" 2>/dev/null)
		[ "$got" = "$want" ] && { ok "$name"; return; }
		n=$((n + 1)); sleep 0.25
	done
	bad "$name: '$got', not '$want'"
}
# card N -- card N is what stdin says, in one step.
card() { mkdir -p $R/cards/$1; cat > $R/cards/$1/next; mv $R/cards/$1/next $R/cards/$1/state; }
unplug() { mv $R/cards/$1 $R/unplugged.$1.$RANDOM; }
level() { sed -n "s/^v;$2 Playback Volume;[^;]*;[^;]*;//p" $R/cards/$1/state; }
put() { LD_PRELOAD=$FAKE_LIB amixer -q -c "$1" sset "$2" "$3"; }
kdcop() { timeout 5 dcop kmix "$@"; }
objects() { kdcop | grep -c "^$1\$"; }
alive() { kill -0 $KMIX 2>/dev/null && [ "$(cut -d' ' -f3 /proc/$KMIX/stat)" != Z ] && echo yes || echo no; }
shot() { import -window root "$OUT/$1.png" 2>/dev/null; }
start_kmix() {
	LD_PRELOAD="${SANITIZER:-} $FAKE_LIB" "$KMIXDIR/kmix" --nofork >> $R/kmix.log 2>&1 &
	KMIX=$!
	local n=0
	while [ $n -lt 60 ] && ! kdcop 2>/dev/null | grep -q '^Mixer0$'; do n=$((n + 1)); sleep 0.25; done
	[ $n -lt 60 ] || { echo "kmix did not start"; cat $R/kmix.log; exit 98; }
	sleep 1
}

Xvfb $DISPLAY -screen 0 900x500x24 -nolisten tcp > $R/xvfb.log 2>&1 &
n=0; while [ $n -lt 40 ] && ! xdpyinfo > /dev/null 2>&1; do n=$((n + 1)); sleep 0.25; done
dcopserver --nofork --nosid > $R/dcop.log 2>&1 &
sleep 1

PCM='v;PCM Playback Volume;100;0;50;50
s;PCM Playback Switch;1;0;1;1'
LINE='v;Line Playback Volume;100;0;40;40
s;Line Playback Switch;1;0;1;1'
MASTER='v;Master Playback Volume;255;-5100;204;204'

# Line is the chosen master channel, by its position, as kmix stores it, and
# PCM is hidden.
printf '[General]\nUseDefaultMaster=false\nMasterMixer=ALSA::Test:1\nMasterMixerDevice=1\nVisible=true\nLabels=true\n[View.output.0.Dev0]\nShow=false\nSplit=false\n[0]\nView.output.Devs=2\n' > "$CONFIG/kmixrc"
printf 'Test\n%s\n%s\n' "$LINE" "$PCM" | card 0
start_kmix
controls() { local n=0; while [ "$(kdcop Mixer0 isAvailableDevice $n)" = true ]; do n=$((n + 1)); done; echo $n; }
shown() { grep -c '^Show=true' "$CONFIG/kmixrc"; }

is "the default card answers as Mixer-1" Test kdcop Mixer-1 mixerName
is "and as Mixer0" Test kdcop Mixer0 mixerName
is "the chosen master is Line" 40 kdcop kmix volume
is "two controls" 2 controls
shot 1-start

# A softvol's "Master" sorts first, so Line moves from 1 to 2.
printf 'Test\n%s\n%s\n%s\n' "$LINE" "$PCM" "$MASTER" | card 0
is "a control added shows" 3 controls
is "the master is still Line" 40 kdcop kmix volume
kdcop kmix setVolume 30
is "and what it sets is Line" "30;30" level 0 Line
is "not PCM, which has its old place" "50;50" level 0 PCM
is "PCM is still hidden, Master and Line are not" 2 shown
shot 2-added

printf 'Test\n%s\n%s\n' "$PCM" "$MASTER" | card 0
is "a control removed goes" 2 controls
is "another is master meanwhile" 80 kdcop kmix volume
printf 'Test\n%s\n%s\n%s\n' "$LINE" "$PCM" "$MASTER" | card 0
is "it comes back" 3 controls
is "as the master" 40 kdcop kmix volume

printf 'Test\n%s\n%s\n%s\n' "$LINE" "${PCM%%[[:space:]]s;*}" "$MASTER" | card 0
sleep 1
is "a control losing its switch is followed" yes alive

printf 'Second\n%s\n' "$PCM" | card 1
is "a card plugged in shows" Second kdcop Mixer1 mixerName
is "the master is on the first still" 40 kdcop kmix volume
shot 3-second
unplug 1
is "and goes when unplugged" 0 objects Mixer1
is "kmix still runs" yes alive
printf 'Second\n%s\n' "$PCM" | card 1
is "and shows when plugged in again" Second kdcop Mixer1 mixerName
unplug 1; unplug 0
is "the last card unplugged goes" 0 objects Mixer0
is "kmix runs without one" yes alive
printf 'Test\n%s\n%s\n%s\n' "$LINE" "$PCM" "$MASTER" | card 0
is "the first card comes back" Test kdcop Mixer0 mixerName
is "and the master with it" 40 kdcop kmix volume
kdcop MainApplication-Interface quit
is "kmix quits" no alive
is "the master is stored by its new position" MasterMixerDevice=2 grep ^MasterMixerDevice "$CONFIG/kmixrc"

# With the default master, a better one takes over, as after a restart.
rm "$CONFIG"/kmix*
printf 'Test\n%s\n' "$PCM" | card 0
start_kmix
is "the default master is PCM" 50 kdcop kmix volume
printf 'Test\n%s\n%s\n' "$PCM" "$MASTER" | card 0
is "then Master, when it comes" 80 kdcop kmix volume
kdcop MainApplication-Interface quit
is "kmix quits" no alive

# Nothing is rebuilt under an open menu: here the one of a slider.
rm "$CONFIG"/kmix*
printf '[General]\nVisible=true\n' > "$CONFIG/kmixrc"
printf 'Test\n%s\n' "$PCM" | card 0
start_kmix
xdotool mousemove 107 170 click 3; sleep 0.5
printf 'Test\n%s\n%s\n' "$PCM" "$LINE" | card 0
sleep 6
shot 4-menu
is "an open menu holds a change back" 1 controls
xdotool key Escape
is "until it closes" 2 controls
is "kmix still runs" yes alive
kdcop MainApplication-Interface quit
is "kmix quits" no alive

# A master chosen in the tray icon's dialog is kept. With no panel the icon
# is a 22x22 window off the screen.
rm "$CONFIG"/kmix*
printf 'Test\n%s\n%s\n' "$PCM" "$LINE" | card 0
start_kmix
for w in $(xdotool search --pid $KMIX); do
	xdotool getwindowgeometry "$w" | grep -q 'Geometry: 22x22' && icon=$w
done
xdotool windowmove "$icon" 500 20; sleep 0.5
xdotool mousemove 510 30 click 3; sleep 0.5
xdotool key Down Down Return; sleep 1
xdotool mousemove 450 112 click 1; sleep 0.3	# Custom
xdotool mousemove 273 195 click 1; sleep 0.3	# Line
xdotool mousemove 480 331 click 1		# OK
is "the master chosen is Line" 40 kdcop kmix volume
kdcop MainApplication-Interface quit
is "kmix quits" no alive
start_kmix
is "and after a restart" 40 kdcop kmix volume
kdcop MainApplication-Interface quit
is "kmix quits" no alive

# Muting by volume. Master has no switch, like a softvol, and PCM has. "Quiet"
# ends at -30 dB, which can be heard.
rm "$CONFIG"/kmix*
printf '[General]\nVisible=true\n' > "$CONFIG/kmixrc"
QUIET='v;Quiet Playback Volume;30;-3000;20;20'
MASTER='v;Master Playback Volume;255;-5100;204;153'
printf 'Test\n%s\n%s\n%s\n' "$PCM" "$MASTER" "$QUIET" | card 0
start_kmix
is "Master is the master" 80 kdcop kmix volume
kdcop kmix toggleMute
is "mute silences it" "0;0" level 0 Master
sleep 1
is "it is still muted after its own events" true kdcop kmix mute
is "and still has its level" 80 kdcop kmix volume
shot 5-muted
kdcop kmix toggleMute
is "unmute restores both channels" "204;153" level 0 Master
is "and it is not muted" false kdcop kmix mute
kdcop kmix setMute true
is "muted again" "0;0" level 0 Master
kdcop kmix setVolume 40
sleep 1
is "a new level does not sound while muted" "0;0" level 0 Master
kdcop kmix setMute false
is "and is there afterwards" "102;102" level 0 Master
kdcop kmix setMute true
is "muted again" "0;0" level 0 Master
put 0 Master 51
is "raised from outside, it is not muted" false kdcop kmix mute
is "and has the new level" 20 kdcop kmix volume
is "which nothing undoes" "51;51" level 0 Master
put 0 Master 0
sleep 1
is "lowered to 0 from outside is not muted" false kdcop kmix mute
put 0 Master 102
is "the level is 40" 40 kdcop kmix volume

kdcop Mixer0 toggleMute 1
is "PCM mutes by its switch" "1;0;0;0" sed -n 's/^s;PCM Playback Switch;//p' $R/cards/0/state
is "and keeps its volume" "50;50" level 0 PCM
kdcop Mixer0 toggleMute 2
sleep 1
is "Quiet is not silent at 0, so does not mute" false kdcop Mixer0 mute 2
is "nor change" "20;20" level 0 Quiet

kdcop kmix setMute true
is "muted" "0;0" level 0 Master
printf 'Test\n%s\n%s\n%s\n' "$(grep PCM $R/cards/0/state)" "$(grep Master $R/cards/0/state)" "$LINE" | card 0
is "Line for Quiet" true kdcop Mixer0 isAvailableDevice 2
is "a rebuild keeps the mute" true kdcop kmix mute
is "and the level" 40 kdcop kmix volume
kill -9 $KMIX; wait $KMIX 2>/dev/null
start_kmix
is "so does a crash" true kdcop kmix mute
is "with its level" 40 kdcop kmix volume
kdcop MainApplication-Interface quit
is "kmix quits" no alive
is "and the card stays silent" "0;0" level 0 Master
ctrl() { LD_PRELOAD="${SANITIZER:-} $FAKE_LIB" timeout 20 "$KMIXDIR/kmixctrl" --nocrashhandler "$@" >> $R/kmix.log 2>&1; }
ctrl --save
is "kmixctrl --save knows the level" volumeL=102 sed -n '/Test.Dev0/,/^$/{/volumeL=/p}' "$CONFIG/kmixctrlrc"
put 0 Master 10
ctrl --restore
is "kmixctrl --restore mutes again" "0;0" level 0 Master
start_kmix
is "muted after a restart" true kdcop kmix mute
kdcop kmix toggleMute
is "and back to the level from before" "102;102" level 0 Master
kdcop MainApplication-Interface quit
is "kmix quits" no alive

# The panel applet has its own list of mixers and the same monitor.
adcop() { timeout 5 dcop applet_host "$@"; }
printf 'Test\n%s\n' "$PCM" | card 0
LD_PRELOAD="${SANITIZER:-} $FAKE_LIB" "$OUT/applet_host" "$KMIXDIR/kmix_panelapplet.so" >> $R/kmix.log 2>&1 &
KMIX=$!
is "the applet has the card" Test adcop Mixer0 mixerName
is "with one control" false adcop Mixer0 isAvailableDevice 1
sleep 1; shot 6-applet
printf 'Test\n%s\n%s\n%s\n' "$PCM" "$MASTER" "$LINE" | card 0
is "and then three" true adcop Mixer0 isAvailableDevice 2
sleep 1; shot 7-applet-added
unplug 0
is "its card unplugged goes" "" adcop Mixer0 mixerName
is "the applet still runs" yes alive
shot 8-applet-none
printf 'Test\n%s\n%s\n' "$PCM" "$LINE" | card 0
is "and shows the card when it is back" Test adcop Mixer0 mixerName
sleep 1; shot 9-applet-back
kill $KMIX

grep -iE 'ERROR: AddressSanitizer|assert|crashed' $R/kmix.log && failed=$((failed + 1))
cp $R/kmix.log "$OUT/kmix.log"
echo "$failed failed"
exit $failed
