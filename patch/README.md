# Patch series

Off-machine backup of the feature branches that otherwise live only in the
local upstream clones. Those clones are gitignored here, and their only
remote is TDE's own Gitea, which we cannot push feature branches to -- so
until a fork exists on `mirror.git.trinitydesktop.org`, these patches are
the only copy of the code that leaves this machine. Committing them here
means a push of this repository preserves the work.

They are a **snapshot**, exported with `git format-patch`. When a branch
changes, re-export it rather than editing the patches by hand.

## What is here

    tdepowersave/feat-lid-panel-off-r141x/   the stable series (r14.1.x)
    tdepowersave/feat-lid-panel-off/         the master twin

    tdebase/fix-lock-fifo-per-user{,-r141x}/     the lock control FIFOs
    tdebase/fix-tdm-session-class{,-r141x}/      the greeter/user session class
    tdebase/fix-lock-resize-retry{,-r141x}/      the locker resize loop bound
    tdebase/fix-directory-mime-default{,-r141x}/ folders open in the file manager
    tdebase/fix-sftp-mtime{,-r141x}/             sftp copies keep their mtime
                                                 (run on master: project.md)
    tdebase/feat-konqueror-xds{,-r141x}/         Konqueror accepts X Direct
                                                 Save drops (run on master)
    tdebase/feat-displayconfig-mirror{,-r141x}/  the Displays module can
                                                 mirror the primary monitor
                                                 (run on master)
    tdebase/fix-twin-shadow-cache-size{,-r141x}/ twin caches the shadow's
                                                 opacity, not the window's
                                                 (run on master)
    tdebase/fix-tdekbdledsync-event-queue{,-r141x}/
                                                 tdekbdledsync reads the events
                                                 it asks for (run on master)
    tdebase/fix-kicker-icon-geometry-gone{,-r141x}/
                                                 no BadWindow for each window
                                                 closed (run on master)
    tdebase/fix-systemdirnotify-log-noise{,-r141x}/
                                                 kded no longer logs every
                                                 directory change (compiled)
    tdebase/fix-kdesktop-trim-after-render{,-r141x}/
                                                 kdesktop returns the memory a
                                                 background took (run on master)

    tqt/fix-xim-close-on-last-context{,-r141x}/  TQt closes the input method it
                                                 is done with (run on master)

    tdelibs/fix-formfactor-dmi-chassis{,-r141x}/ form factor from the SMBIOS
                                                 chassis type (run on master)
    tdelibs/fix-hotplug-rule-all-conditions{,-r141x}/
                                                 a display hotplug rule
                                                 applies only when it holds
                                                 (run on master)
    tdelibs/fix-display-profile-output-bounds{,-r141x}/
                                                 a profile with more screens
                                                 than outputs no longer
                                                 crashes (run on master)
    tdelibs/fix-randr-primary-output{,-r141x}/   the primary output is the
                                                 one RandR names (run on
                                                 master)
    tdelibs/fix-dcop-rejected-keeps-tdeinit{,-r141x}/
                                                 a program dcopserver
                                                 rejects no longer takes
                                                 over the session's tdeinit
                                                 (run on master)

    libr/fix-keep-relro-and-symbols{,-r141x}/    RELRO and .symtab survive a
                                                 libr rewrite (built, tested)

    tdenetwork/fix-lisa-detach-stdio{,-r141x}/   lisa lets go of the stream it
                                                 was started with (built,
                                                 test/lisa-detach)

    tdemultimedia/feat-kmix-refresh{,-r141x}/    kmix follows controls and
                                                 cards that come and go
                                                 (run on master)
    tdemultimedia/feat-kmix-soft-mute{,-r141x}/  kmix mutes a control without
                                                 a switch; on top of
                                                 feat-kmix-refresh (run on
                                                 master)
    tdemultimedia/fix-kmix-master-setting{,-r141x}/ kmix remembers the chosen
                                                 master channel; stands alone
                                                 (run on master)

Each tdebase branch is a single commit, exported for both the master and
the r14.1.x line. As with tdepowersave, the r141x side is the one built and
installed here.

Both are the same thirteen commits -- the docked lid policy, the form-factor
(`hasLid`) fix, the lock-mode combo, the per-scheme netcfgd profile, the
inhibit toggle, the panel-off mechanism, the display-off split with its
backlight-only checkbox, and the autosuspend countdown cancelling on
activity. The **r141x series is the authoritative one**: it
is what was built into the installed `+lidfix` packages and tested on the
live desktop. The master twin was produced by cherry-pick. On 2026-11-12 it was
compiled unit by unit against TDE 14.2 headers, which found two
`r14.1.x` include names in 0007 that `master` does not have. They are
corrected, and every changed unit now compiles. On 2026-11-13 it was
built whole, linked and run against the installed TDE 14.2. The run found
0007 drawing its Networking page over the first scheme page when `ncfg`
is absent; 0007 is fixed on both lines (project.md, *The master
tdepowersave series, linked and run*).

The panel-off branch is stacked on the docked branch, so this series
already contains every commit of `feat/lid-docked`; there is no separate
export for it.

## Splitting the tdepowersave series into its pull requests

The thirteen commits are five upstream pull requests, sharing a branch
only locally. Each group below was applied by itself with `git am` to
`origin/master` and to `origin/r14.1.x`, measured 2026-11-12:

    PR                                 patches                      alone?
    fix/autosuspend-cancel-on-activity 0013                         yes
    feat/netcfgd-profile               0007                         yes
    feat/lid-docked                    0001-0006                    yes
    feat/inhibit-toggle                feat-inhibit-toggle{,-r141x}/ see below
    feat/lid-panel-off                 0009-0012, on lid-docked     needs both
                                       and inhibit

**The inhibit toggle, 0008, does not apply alone.** Its lid hunk is
anchored on the comment `feat/lid-docked` adds to `handleLidEvent()`.
`feat-inhibit-toggle{,-r141x}/` hold it re-anchored on stock's
`// handle screen lock`. The added lines are identical to 0008's
(compared mechanically), and the author and date are carried over.

**Panel-off needs both lid-docked and inhibit beneath it**, because its
display-off step is placed ahead of the inhibit gate. Submit it after
both, or as a series stacked on them. The netcfgd profile is not
beneath it: 0001-0006, 0008, 0009-0012 apply in that order without
0007.

## Re-exporting

    cd <tdepowersave clone>
    git format-patch --zero-commit --no-signature \
        -o <this>/tdepowersave/feat-lid-panel-off-r141x \
        origin/r14.1.x..feat/lid-panel-off-r141x

The range names the branch's own commits rather than a count. The command
said `-12` until the series grew to thirteen, and a stale count drops the
newest commit from the export without any error.

## Applying

    cd <a fresh r14.1.6 tdepowersave clone>
    git checkout -b feat/lid-panel-off-r141x r14.1.6
    git am <this>/tdepowersave/feat-lid-panel-off-r141x/*.patch

## Before these go upstream

`make patches`, after `make upstream`, tries every series on the branch it is
for and checks that each commit has its `Signed-off-by:`. A series that no
longer applies is re-exported from a current base, and the added and removed
lines are compared with the old ones.
