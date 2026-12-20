#!/bin/bash
# harness.sh PROGRAM [PLUGIN] -- run PROGRAM on an Xvfb of its own, with the X
# input method plugin of TQt replaced by PLUGIN if one is given. Everything
# runs in private user, mount and PID namespaces with its own /tmp and HOME, so
# it all ends with this script. The only loop waits ten seconds at most.
set -u
if [ -z "${XIM_IN_NS:-}" ]; then
	exec unshare -r -m --pid --fork --kill-child --mount-proc \
		env XIM_IN_NS=1 bash "$0" "$@"
fi
P=/usr/lib/x86_64-linux-gnu/tqt3/plugins/inputmethods
if [ $# = 2 ]; then
	mount --bind "$2" $P/libqxim.so || exit 2
fi
# Opened before /tmp goes, since the program may be under it.
exec 8< "$1"
mount -t tmpfs tmpfs /tmp || exit 2
cat <&8 > /tmp/dialogs && chmod 755 /tmp/dialogs || exit 2
export HOME=/tmp DISPLAY=:73 LC_ALL=en_US.UTF-8
unset XMODIFIERS
Xvfb :73 -noreset > /tmp/xvfb.log 2>&1 &
for _ in $(seq 20); do xdpyinfo > /dev/null 2>&1 && break; sleep 0.5; done
setxkbmap us -option compose:ralt
/tmp/dialogs 60 2> /dev/null
