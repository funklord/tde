#!/bin/bash
# harness.sh LABEL -- does a TDE program that dcopserver rejects take over
# the session's tdeinit?
#
# Starts a session on nested display :9 (Xvfb, then tdeinit, which starts
# dcopserver, tdelauncher and kded) with XDG_RUNTIME_DIR set, as a login
# does. Runs kdialog once with that environment, as the control, and once
# without XDG_RUNTIME_DIR, so libICE looks for its cookies in
# ~/.ICEauthority, finds none, and dcopserver rejects the connection. Then
# asks whether tdeinit's two sockets still answer and whether tdelauncher
# is still registered with DCOP. Exit status 0 if the session survived,
# 1 if it was taken over, 2 if the run proves nothing (the session never
# came up, or kdialog crashed).
#
# $SHIM, if set, is preloaded into kdialog (and only kdialog), so the same
# installed binaries are the control and the subject.
#
# It re-executes itself inside unprivileged user, mount, PID and network
# namespaces, mapped back to the calling user, so every process started
# here dies when it exits. /tmp is a private tmpfs and HOME is under out/,
# so the X lock, tdeinit's sockets in /tmp/tdesocket-$USER, dcopserver's
# ~/.DCOPserver_* files and the ICE cookies go with it, and the network
# namespace keeps Xvfb's and ICE's abstract sockets off the host's. No
# loops except bounded waits; each kdialog runs under timeout.
#
# Bound it from outside with `timeout -k`: the shell inside is the PID
# namespace's init, which ignores SIGTERM, so a plain timeout's TERM
# leaves it running. SIGKILL to the outer unshare takes the namespace
# down with it (--kill-child). A plain `timeout 120` once ran past four
# minutes here.
set -u
LABEL=$1
HERE=$(cd "$(dirname "$0")" && pwd)
if [ -z "${TAKEOVER_IN_NS:-}" ]; then
	exec unshare -r -m -n --pid --fork --kill-child --mount-proc \
		bash -c 'mount -t tmpfs tmpfs /tmp && exec "$@"' sh \
		env TAKEOVER_IN_NS=1 unshare --user --map-user="$(id -u)" \
		--map-group="$(id -g)" bash "$0" "$@"
fi
unset DISPLAY DCOPSERVER ICEAUTHORITY SESSION_MANAGER DBUS_SESSION_BUS_ADDRESS
OUT=$HERE/out/$LABEL
rm -rf "$OUT"; mkdir -p "$OUT/home" "$OUT/tdehome"
export HOME=$OUT/home TDEHOME=$OUT/tdehome PATH=/opt/trinity/bin:$PATH
export XDG_RUNTIME_DIR=/tmp/run
mkdir -m 0700 /tmp/run
SOCKDIR=/tmp/tdesocket-$(id -un)

Xvfb :9 -screen 0 1024x768x24 -nolisten tcp > "$OUT/xvfb.log" 2>&1 &
n=0
while [ $n -lt 20 ]; do
	DISPLAY=:9 xdpyinfo >/dev/null 2>&1 && break
	n=$((n + 1)); sleep 0.5
done
export DISPLAY=:9

# Does a socket answer? A refused connect is the fault's signature.
answers() {
	python3 -c 'import socket,sys
s = socket.socket(socket.AF_UNIX)
try:
	s.connect(sys.argv[1]); print("answers")
except OSError as e:
	print("refused" if e.errno == 111 else "missing" if e.errno == 2 else str(e))' "$1"
}
state() {
	echo "  $1:"
	echo "    tdeinit__9   $(answers "$SOCKDIR/tdeinit__9")"
	echo "    tdeinit-:9   $(answers "$SOCKDIR/tdeinit-:9")"
	echo "    tdelauncher  $(timeout 10 dcop 2>/dev/null | grep -c '^tdelauncher$') on DCOP"
	echo "    tdeinit      $(pgrep -c -x tdeinit) running"
}

# COLD=1: no session at all, so startKdeinit() must still start one.
# kdialog runs in the background and the state is read while it waits.
if [ -n "${COLD:-}" ]; then
	echo "=== $LABEL, cold${SHIM:+ (kdialog preloads $SHIM)}"
	env ${SHIM:+LD_PRELOAD=$SHIM} timeout 15 kdialog --msgbox cold \
		> "$OUT/cold.log" 2>&1 &
	kpid=$!
	sleep 8
	state "kdialog started with no session"
	started=$(answers "$SOCKDIR/tdeinit__9")
	# kdialog's pid, never a bare wait: that also waits for Xvfb, forever.
	wait $kpid
	if grep -q 'TDECrash' "$OUT/cold.log"; then
		echo "  RESULT $LABEL cold: kdialog crashed, so this run proves nothing"
		exit 2
	fi
	if [ "$started" = answers ]; then
		echo "  RESULT $LABEL cold: kdialog started tdeinit"
		exit 0
	fi
	echo "  RESULT $LABEL cold: nothing was started"
	exit 1
fi

timeout 30 tdeinit > "$OUT/tdeinit.log" 2>&1
sleep 2
echo "=== $LABEL${SHIM:+ (kdialog preloads $SHIM)}"
state "session up"
if [ "$(answers "$SOCKDIR/tdeinit__9")" != answers ]; then
	echo "  the session did not come up; see $OUT/tdeinit.log"
	exit 2
fi

# kdialog --msgbox waits for a click nobody gives, so each run ends at its
# timeout; a run the fault takes down ends sooner.
env ${SHIM:+LD_PRELOAD=$SHIM} timeout 8 kdialog --msgbox control \
	> "$OUT/control.log" 2>&1
sleep 1
state "after kdialog with XDG_RUNTIME_DIR"
env -u XDG_RUNTIME_DIR ${SHIM:+LD_PRELOAD=$SHIM} timeout 8 kdialog --msgbox test \
	> "$OUT/rejected.log" 2>&1
sleep 2
state "after kdialog without XDG_RUNTIME_DIR"
grep -h 'Shutting down running client\|Communication error\|rejected' \
	"$OUT"/*.log | sort | uniq -c | sed 's/^/    log: /'

# A kdialog that crashed never reached tdeinit, so its run shows nothing
# either way: a shim built with the wrong layout once did exactly that and
# read as a pass.
if grep -q 'TDECrash' "$OUT/control.log" "$OUT/rejected.log"; then
	echo "  RESULT $LABEL: kdialog crashed, so this run proves nothing"
	exit 2
fi

if [ "$(answers "$SOCKDIR/tdeinit__9")" = answers ] &&
	[ "$(timeout 10 dcop 2>/dev/null | grep -c '^tdelauncher$')" = 1 ]; then
	echo "  RESULT $LABEL: the session's launcher survived"
	exit 0
fi
echo "  RESULT $LABEL: the session's launcher was taken over"
exit 1
