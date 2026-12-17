#!/bin/sh
# check-patches.sh -- does every series in patch/ still apply to the branch
# it is for, as last fetched, and carry a sign-off? Each is tried in a
# worktree of its own under a temporary directory, so no checkout and no
# branch is touched. One pass over patch/*/*/; prints only what is wrong.
set -u
cd "$(dirname "$0")/.." || exit 1
TOP=$PWD
TMP=$(mktemp -d) || exit 1
trap 'rm -rf "$TMP"' EXIT
bad=0 count=0
for dir in patch/*/*/; do
	dir=${dir%/}; name=${dir##*/}; repo=${dir#patch/}; repo=${repo%%/*}
	[ -d "$repo/.git" ] || { echo "$dir: no clone of $repo, run make upstream"; bad=$((bad + 1)); continue; }
	case $name in *-r141x) branch=r14.1.x line=-r141x ;; *) branch=master line= ;; esac
	below=
	case $name in feat-kmix-soft-mute*) below=patch/tdemultimedia/feat-kmix-refresh$line ;; esac
	tree=$TMP/$count; count=$((count + 1))
	git -C "$repo" worktree add -q --detach "$tree" "origin/$branch" || exit 1
	for part in $below $dir; do
		git -C "$tree" am -q "$TOP/$part"/*.patch > "$TMP/log" 2>&1 && continue
		echo "$part: does not apply to $repo $branch: $(grep -m1 'patch failed' "$TMP/log")"
		bad=$((bad + 1))
		break
	done
	git -C "$repo" worktree remove --force "$tree"
	for patch in "$dir"/*.patch; do
		grep -q '^Signed-off-by: ' "$patch" || { echo "$patch: not signed off"; bad=$((bad + 1)); }
	done
done
[ "$count" -gt 0 ] || { echo "no series found"; exit 1; }
echo "$count series tried, $bad fault(s)"
[ "$bad" = 0 ]
