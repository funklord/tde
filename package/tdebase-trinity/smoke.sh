#!/bin/bash
# smoke.sh -- check four fixes in what is installed at /opt/trinity, or what
# ../as-installed has laid over it:
#
#   lock   kdesktop_lock makes its two FIFOs in the user's own directory
#   sftp   a file copied over sftp keeps its date
#   mime   gio opens a folder in Konqueror, not in Cervisia
#   tdm    tdm sets the session class
#
# The other tdebase fixes have harnesses of their own, test/xds-drop and
# test/hotplug-rules/mirror-ui.sh. Exits with the number that failed.
#
# It re-executes itself in user, mount, network and PID namespaces, mapped
# back to the calling user, with a private /tmp and an ~/.ssh of its own
# bound over the real one: libssh finds it through getpwuid, not $HOME.
# Every process dies with it, and nothing here locks the live screen.
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
if [ -z "${SMOKE_IN_NS:-}" ]; then
	REAL_HOME=$(getent passwd "$(id -un)" | cut -d: -f6)
	mkdir -p "$HERE/out"
	exec timeout -k 10 110 unshare -r -m -n --pid --fork --kill-child --mount-proc bash -c "
		mount -t tmpfs tmpfs /tmp && mkdir -m 0700 /tmp/ssh &&
		mount --bind /tmp/ssh '$REAL_HOME/.ssh' && ip link set lo up &&
		mkdir -m 0555 /tmp/tdesocket-global &&
		exec unshare --user --map-user=$(id -u) --map-group=$(id -g) \
			env -u XDG_SESSION_ID -u DISPLAY -u SESSION_MANAGER -u DBUS_SESSION_BUS_ADDRESS \
			-u DCOPSERVER -u SSH_AUTH_SOCK SMOKE_IN_NS=1 bash '$0'"
fi
export HOME=/tmp/home TDEHOME=/tmp/home/tde DISPLAY=:9 PATH=/opt/trinity/bin:/usr/sbin:$PATH
mkdir -p $HOME
failed=0
check() { if [ "$2" = "$3" ]; then echo "ok    $1"; else echo "FAIL  $1: '$2', not '$3'"; failed=$((failed + 1)); fi; }

Xvfb $DISPLAY -screen 0 800x600x24 -nolisten tcp > /tmp/xvfb.log 2>&1 &
sleep 2
dcopserver --nofork --nosid > /tmp/dcop.log 2>&1 &
sleep 1

# /tmp/tdesocket-global is root's on a real machine, so it is not writable
# here either.
timeout 8 kdesktop_lock --dontlock > /tmp/lock.log 2>&1
check "lock: both FIFOs are the user's" \
	"$(find "/tmp/tdesocket-$(id -un)" -name 'kdesktoplockcontrol*-9' -type p -perm 0600 2> /dev/null | wc -l)" 2

mkdir -p /tmp/sshd /tmp/data
ssh-keygen -q -t ed25519 -N '' -f /tmp/sshd/host
ssh-keygen -q -t ed25519 -N '' -f /tmp/ssh/id_ed25519
cp /tmp/ssh/id_ed25519.pub /tmp/ssh/authorized_keys
echo "[127.0.0.1]:22722 $(cut -d' ' -f1,2 /tmp/sshd/host.pub)" > /tmp/ssh/known_hosts
chmod 600 /tmp/ssh/*
printf 'Port 22722\nListenAddress 127.0.0.1\nHostKey /tmp/sshd/host\nPidFile none\nStrictModes no\nUsePAM no\nAuthorizedKeysFile /tmp/ssh/authorized_keys\nSubsystem sftp internal-sftp\n' > /tmp/sshd/config
"$(command -v sshd)" -D -f /tmp/sshd/config > /tmp/sshd/log 2>&1 &
echo content > /tmp/data/old
touch -d '2020-01-02 03:04:05' /tmp/data/old
tdeinit --no-kded > /tmp/tdeinit.log 2>&1
sleep 3
timeout 40 kfmclient copy "sftp://$(id -un)@127.0.0.1:22722/tmp/data/old" /tmp/data/copy > /tmp/kfm.log 2>&1
n=0; while [ ! -s /tmp/data/copy ] && [ $n -lt 20 ]; do n=$((n + 1)); sleep 0.5; done
sleep 1
check "sftp: the copy is whole" "$(cat /tmp/data/copy 2> /dev/null)" content
check "sftp: and keeps its date" "$(stat -c %y /tmp/data/copy 2> /dev/null | cut -d. -f1)" "2020-01-02 03:04:05"

check "mime: a folder opens in Konqueror" \
	"$(XDG_CURRENT_DESKTOP=TDE XDG_DATA_DIRS=/opt/trinity/share:/usr/share XDG_CONFIG_DIRS=/etc/xdg \
		gio mime inode/directory 2>&1 | sed -n '1s/.*: //p')" tde-kfmclient_dir.desktop
check "tdm: the session class is set" "$(grep -c 'XDG_SESSION_CLASS=user' /opt/trinity/bin/tdm)" 1
echo "$failed failed"
exit $failed
