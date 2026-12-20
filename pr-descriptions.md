# Pull request descriptions

Ready to paste into `mirror.git.trinitydesktop.org`. One per branch pair.

Every commit but those of PRs 23 to 28 carries the holder's
`Signed-off-by:`. TDE carries the DCO, and
the holder confirmed it on 2026-12-17 for PRs 8 to 20 and lisa's, and for
the changed forms of PRs 11 and 12. PR 21 and the amber light in PR 20 were
written just after that answer. `make patches` checks that each series
still applies upstream, so run it after `make upstream` before submitting.

Each fix is developed on `master` and backported to `r14.1.x`; the
diffstats match, which is what says the backport changed nothing. Whether
upstream wants both branches or only `master` is theirs to say.

---

## PR 1 -- tdebase: `fix/lock-fifo-per-user`

**Title:** `kdesktop: put the lock control FIFOs in the per-user socket directory`

kdesktop_lock creates two control FIFOs and, on a normal desktop, has
never been able to create either of them.

They are placed in `/tmp/tdesocket-global`, which tdm creates as root
before anyone logs in, so `mknod()` fails with `EACCES` on every lock
attempt for an ordinary user. On the machine this was found on it produced
**83 identical warnings in a single session**:

    [kdesktop_lock] Warning: unable to create control socket
    '/tmp/tdesocket-global/kdesktoplockcontrol-0'.
    Interactive logon modules may not function properly.

Neither `mknod()` nor `mkdir()` had its return value read, so the failure
surfaced only through that message and reads as a warning about an
optional feature rather than a feature that has never once worked.

The directory creation could not have helped even without the ownership
problem: `mkdir(FIFO_DIR, 0644)` asks for a directory with no execute bit,
which cannot be entered to create anything inside it.

### Why the path moves rather than the permissions loosening

These FIFOs are privileged. The inbound one accepts commands that dismiss
the unlock dialog and display arbitrary text (`processInputPipeCommand`,
cases `C`, `T`, `E`/`W`/`I`/`K`); the outbound one carries the PIN the user
has typed. Making the shared directory writable so each user could create
their own nodes would let any local user pre-create another user's control
socket, drive their lock screen and read their PIN -- a worse fault than
the one being fixed.

`TDEGlobal::dirs()->saveLocation("socket")` is per-user and per-host and
tdelibs creates it mode 0700, which is what these need. Both FIFOs are
created 0600 rather than the inbound one being world-readable. A
privileged helper running as root reaches them exactly as before; a module
running as another user no longer can.

Also: a failing `mknod()` is reported with its `errno`, an existing FIFO is
treated as the success it is, and the process-wide `umask(0)` is dropped
rather than restored -- this runs in a worker thread, so it affected every
file the rest of the process created, and it was never needed, since a
umask only clears bits and the `chmod` sets the mode outright.

### Testing

Built and run against the unpatched binary as a control, on a nested X
display. Both cases start from a directory verified empty:

    unpatched   0 FIFOs created, warning printed
    patched     2 FIFOs created (prw------- 0600), no warning

Installed on a live TDE 14.1.6 desktop: the FIFOs now appear on locking,
and the warning that fired 83 times per session fires not at all.

On `master`, built against TDE 14.2 and run on a nested display beside
the installed 14.2 `kdesktop_lock` as the control: stock still cannot
create `/tmp/tdesocket-global/kdesktoplockcontrol-9`, and the patched
locker creates both FIFOs 0600 in the per-user socket directory.

---

## PR 2 -- tdebase: `fix/tdm-session-class`

**Title:** `tdm: classify the user's session as a user session, not a greeter`

tdm registers every logged-in session with logind as class `greeter`.

`XDG_SESSION_CLASS=greeter` is put into the PAM environment by
`doPAMAuth()`, which authenticates the person logging in, and the same PAM
handle is carried through to `pam_open_session()` with nothing resetting it
in between. There is exactly one `pam_start()` and one `pam_open_session()`
in the backend and the greeter has no PAM session of its own, so the only
session that value ever reached was the user's.

The cost is that such a session is not lockable. systemd gates this on the
class directly, in `src/login/logind-session.h`:

    /* Which session classes have a lock screen concept? */
    #define SESSION_CLASS_CAN_LOCK(class) \
            (IN_SET((class), SESSION_USER, SESSION_USER_EARLY))

`SESSION_GREETER` is excluded there and in `SESSION_CLASS_CAN_STOP_ON_IDLE`,
and those two are the whole difference -- `CAN_IDLE`, `CAN_DISPLAY`,
`CAN_TAKE_DEVICE` and `CAN_CHANGE_TYPE` all admit a greeter already. So
this restores lockability and stop-on-idle and changes nothing else.
`CanLock` is a const property fixed at session creation, so nothing can
correct it at runtime: `loginctl lock-session`, the `Lock` and `Unlock`
signals and `SetLockedHint` are all inert for the logged-in user.

Observed before the change, on TDE 14.1.6:

    Service=tdm-trinity  Type=x11  Class=greeter  CanLock=no

It cannot ever have worked as intended, either: pam_systemd acts in the
session phase rather than the authentication phase, so a class set before
`pam_authenticate()` has no effect until a session is opened, and the only
session opened here belongs to the user.

The value is set where the code already observes that the greeter has gone,
immediately before the session is opened, and `pam_putenv()`'s result is
read rather than discarded.

This changes what logind is told about the session. It does not change who
may authenticate and grants no new rights: a session classified as a user
session is what an ordinary login already is everywhere else.

### Testing

Compiled with `-DWITH_PAM=ON` and verified in the binary rather than the
build log -- the object carries `XDG_SESSION_CLASS=user` and zero
occurrences of `=greeter`. Installed on a live desktop; after the next
login:

    before:  Class=greeter  CanLock=no
    after:   Class=user     CanLock=yes

A reboot is required to observe it, the class being fixed at session
creation.

---

## PR 3 -- tdepowersave: `feat/lid-docked`

**Title:** `feature: skip the lid-close action while an external display is on`

Closing the lid of a docked machine suspends it, even though the session
remains perfectly usable on the external screen.

logind would not do this: its default is `HandleLidSwitchDocked=ignore`.
tdepowersave never reaches that default, because it takes a **block**
inhibitor on `handle-lid-switch` and so owns the event outright, and it has
no notion of being docked.

    $ systemd-inhibit --list
    TDEPowersave ... handle-lid-switch ... block

`screen::externalDisplayConnected()` asks RandR whether any connector other
than the built-in panel is connected, identifying the panel by name as
every driver spells it: `eDP`, `LVDS`, `DSI`.

It calls `XRRGetScreenResourcesCurrent` rather than
`XRRGetScreenResources` deliberately -- the latter forces a DDC probe of
every connector, which is slow and is the last kind of traffic to generate
from a lid event. The calls run under the file's own error handler, since
this is invoked while the display is changing, which is precisely when an
output can be removed between listing the resources and asking about one of
them.

Only the **action** is suppressed. Locking keeps its own setting, which is
how logind splits the two: closing the lid of a docked machine should not
power it down, but it may still be a reason to lock the screen.

`ignoreLidCloseWhenDocked` defaults to true, so the behaviour matches the
platform default the inhibitor currently overrides. Anyone who wants the
old unconditional action sets it to false.

### Testing

A probe linked against the built object rather than a reimplementation of
the query, so the test cannot drift from the code:

    laptop panel only (eDP-1 connected)        ->  false
    sole output not named like a panel         ->  true

The two disagree, which is what makes the result meaningful.

**Not tested on hardware**: this reaches the RandR query and the name
matching. A real hotplug, a real DisplayPort connector and the lid event
that calls it are not exercised, and want a physical external display.

---

## PR 4 -- tdepowersave: `feat/lid-panel-off`

**Title:** `feature: switch the internal display off on lid close, backlight only optional`

Closing the lid leaves the built-in panel lit, and turning it off is
tangled together with locking and suspending rather than being its own
decision. Two modes make it visible: with power management inhibited, or
with an external display connected, the lid-close handler returned early and
did nothing, so the internal panel -- which nobody can see under a shut lid
-- stayed on. Upstream's `forceDpmsOffOnLidClose` did blank it, but only in
the undocked lock path, and through `xset dpms force off`, which is global
and so cannot be used while docked without blanking the external display
too.

Powering the internal panel off becomes its own step, run first and
unconditionally on lid close while the session is active, before the inhibit
gate and independent of lock, suspend and the docked policy.
`powerSaveInternalDisplay()` picks the mechanism and records what it did so
the lid-open path undoes exactly that:

- **docked** (an external display is driving): the internal output is
  disabled entirely, light and drive both, and the external is left
  untouched. `disableInternalPanel()` refuses if that would leave nothing
  displaying, and lid-open restores it.
- **alone** (the internal panel is the only display): DPMS off -- a power
  state rather than a configuration change, so no transient zero-display
  state, and it restores on the next input event. Global DPMS is safe here
  precisely because there is no external display for it to blank.
- **backlight only**: the backlight is dimmed to nothing and no display
  configuration or power state is touched at all.

### The compatibility option

`lidDisplayLightOnly`, a checkbox in the lid-close button configuration
("On lid close, switch off only the backlight, not the display"), selects
that third mechanism. It exists for desktops and software that break when
the display configuration changes, or that cannot survive a transient
zero-display state: ticked, a lid close only dims the backlight and never
touches the display; unticked, the display itself is switched off, which is
the default. It is shown only when the machine has a lid, exactly as the
lock-mode combo and the docked-action option are.

`forceDpmsOffOnLidClose` becomes the single master enable for all of this,
default on. Its name is now historical -- it once forced only DPMS -- and is
kept so existing configurations and an existing `=false` opt-out still read.

### What it deliberately does not do

- **Run under XWayland**, where outputs are virtual and disabling them is
  meaningless.
- **Handle multiple internal panels.** A dual-panel laptop has two eDPs and
  only one is behind the lid; the panel-off helper refuses rather than guess.

### Testing

Built as a Debian package and installed on a live TDE 14.1.6 desktop, with
the built binary confirmed to match the branch (the new config key present,
the retired one absent). On the single internal display this machine has:

    inhibit + lid close     internal panel goes dark (DPMS), machine awake
    backlight-only + lid     backlight dims, display left configured

Both observed on the running desktop; the checkbox renders and enables Apply
like its siblings.

**Not tested on hardware**: the docked path -- `disableInternalPanel()` on
lid close, external display staying lit -- reaches the RandR output disable
and wants a real second display, as does the restore across a docked lid
cycle.

### Note on the branch

This branch sits on `feat/lid-docked` (PR 3) and reuses its docked
detection and RandR helpers, so it should be reviewed after it. The four
commits here -- the panel-off mechanism, the display-off split, the
backlight-only checkbox and its signal fix -- are the whole of this PR. The
underlying `feat/lid-docked` has itself grown since PR 3 was written (the
docked policy is now configurable as two independent settings rather than
one `ignoreLidCloseWhenDocked` flag, plus the form-factor/`hasLid` fix and
the lock-mode combo). PR 3's description wants refreshing before that branch
goes up. The inhibit toggle and the netcfgd profile are now PRs 12 and 11.
**This PR needs PR 12 beneath it as well as PR 3**: its display-off step
sits ahead of the inhibit gate, and 0009-0012 do not apply without 0008.
They do apply without the netcfgd profile.

---

## PR 5 -- tdebase: `fix/lock-resize-retry`

**Title:** `kdesktop: bound the retry that finishes a desktop resize`

`doDesktopResizeFinish()` re-armed itself at zero milliseconds for as long
as `closeCurrentWindow()` kept reporting true, with no cap on the number of
attempts. That function reports true for as long as anything remains in
`mDialogs`, and a dialog leaves that list only once its `exec()` has
returned -- so a dialog that declines to close turns this into a busy loop
at whatever rate the event loop turns: the screen stays mid-resize, the
resize never finishes, and the process sits on a core indefinitely.

Retry on a real interval rather than as fast as possible, and give up after
a bounded time rather than never. Fifty milliseconds and forty attempts is
two seconds, generous for a dialog that is going to close at all. Finishing
the resize with a stale dialog on screen is the better of the two outcomes
once the budget is gone, so the giving-up path falls through rather than
returning, and puts `mClosingWindows` and `mForceReject` back to rest so the
next resize starts clean.

The wait on `mDialogControlLock` in the same function is bounded while here.
Every site that sets that flag clears it before returning, so the ceiling
should not be reachable; it is bounded because an unbounded spin inside a
screen locker is a hang with no way out for whoever is sitting in front of
it.

This matters more than its rarity suggests: a desktop resize while the
screen is locked is exactly what a laptop does when its lid closes onto an
external display, and anything that disables an output on lid close would
make it the common case rather than the unusual one.

### Testing

The trigger is a dialog that declines to close, which has not been
reproduced, so the bounded branch is not runtime-tested. The ordinary
path is. On `master`, with the screen locked and the unlock dialog open,
a RandR resize from 1280x900 to 1600x1000 on a nested Xephyr completes
with the patched locker exactly as with the unpatched one. The locker
uses 0.14 s of CPU in the next 10 s and redraws the dialog centred on
the new size.

---

## PR 6 -- tdebase: `fix/directory-mime-default`

**Title:** `konqueror: name the file manager as the default for inode/directory`

An application outside TDE asking to open a folder gets Cervisia, which then
reports that the folder is not a CVS folder. Anything using `xdg-open` or
`gio` reaches it, so this is what GTK programs do when they offer to show a
download in its folder.

Nothing chose Cervisia. With no default recorded for a type, the choice
falls to whatever sorts first in `mimeinfo.cache` among the desktop files
claiming it:

    inode/directory=tde-cervisia.desktop;tde-kfmclient_dir.desktop;

Cervisia claims `inode/directory` because it is a Konqueror view for CVS
working copies, and "cervisia" sorts before "kfmclient". That is the whole
mechanism.

Its claim is not wrong and cannot simply be dropped: Cervisia registers no
service file of its own, so that `MimeType` line is how the KPart is
registered, and removing it would take the CVS view out of Konqueror. Naming
the file manager settles the question without touching Cervisia.

Ship the defaults list under the name a TDE session reads,
`tde-mimeapps.list`, so it applies when `XDG_CURRENT_DESKTOP` names TDE and
leaves a machine running another desktop alone. It installs beside the
application directories rather than inside `XDG_APPS_INSTALL_DIR` (which is
`applications/tde`): the specification looks for the list in `applications/`
itself.

### Testing

Verified by building into a staging prefix and putting it ahead in
`XDG_DATA_DIRS`, with a config home of its own so no user setting could
answer instead: the query returns the file manager with the staged tree
present and Cervisia without it.

**The Debian packaging needs a line as well.** `konqueror-trinity.install` in
`TDE/tde-packaging` names every file, so without this one the list is built
and left out of the package:

    debian/tmp/opt/trinity/share/applications/tde-mimeapps.list

---

## PR 7 -- tdepowersave: the autosuspend cancel-on-activity fix

**Title:** `feature: cancel the autosuspend countdown when the user is active again`

**Branch note:** it shares a branch with the lid work only by accident of
development order. Measured 2026-11-12, the single commit (0013) applies by
itself to both `master` and `r14.1.x`, so it goes up as its own
`fix/autosuspend-cancel-on-activity` branch.

The machine suspends after the screen is woken by a mouse move, with a
countdown window that demands the Cancel button or it suspends anyway.

The inactivity monitor fires `inactivityTimeExpired` and then stops -- the
check does not rearm after emitting. `do_autosuspendWarn` shows the
countdown, and from there nothing watches the X idle time, so moving the
mouse or pressing a key does not reach the countdown at all. The only way to
stop it was the Cancel button, which is exactly what someone is not reaching
for in the second after their screen lights up.

`autodimm` already solved "the user is active again": a one-second poll
(`startCheckForActivity` / `pollActivity`) that emits `UserIsActiveAgain`
when the idle time drops, used to re-brighten the display. That poll moves
down into the shared `inactivity` base class, so `autosuspend` -- until now
an empty subclass -- gets it too; `autodimm` is unchanged in behaviour, just
relocated. `do_autosuspendWarn` calls `startCheckForActivity()` after showing
the dialog, and `UserIsActiveAgain` is wired to close the countdown. Because
the dialog is `WDestructiveClose`, closing it with time remaining emits
`dialogClosed(true)`, which routes through the existing `do_autosuspend(true)`
cancel path -- stop, do not suspend, restart monitoring -- exactly as the
Cancel button does. The `countdown` pointer is nulled there so a late
activity poll cannot close a dialog that has already gone.

### Testing

Built and installed on a live TDE 14.1.6 desktop and confirmed by use: with
the autosuspend countdown showing, moving the mouse cancels it and the
machine stays awake; leaving the machine idle still suspends as before.

Repeated on `master` against TDE 14.2 on a nested display, with
`/sys/power/state` replaced by a scratch file in a mount namespace so
that a suspend is only recorded. Without the change, moving the mouse
during the countdown still suspends. With it, the countdown cancels.
Left idle, it still suspends.

---

## PR 8 -- tdebase: `fix/sftp-mtime`

**Title:** `tdeioslave/sftp: report the creation time as a creation time`

Every file copied over sftp gets a modification time of 1 January 1970.
The content is right; only the time is wrong. file:// and fish:// copies
keep theirs. Reproduced against stock OpenSSH with a key login:

    kfmclient copy sftp://user@127.0.0.1:2299/tmp/x/hello.txt file:///tmp/got/
    stat -c %y /tmp/got/hello.txt      # 1970-01-01 01:00:00 CET

`stat()` and `listDir()` append the server's creation time under
`UDS_MODIFICATION_TIME`, directly after the real modification time. The
copy job (`tdeio/job.cpp`) walks the entry and assigns `info.mtime` on
every matching atom, so the last one wins. OpenSSH speaks SFTP version 3,
which has no creation time, so libssh leaves `createtime` at zero.

Report it as `UDS_CREATION_TIME`, which the copy job already reads, and
only when the server sent one (`SSH_FILEXFER_ATTR_CREATETIME`). An
unknown creation time is better left out than reported as 1970. The line
came in with the backported slave in `fd94618b`.

### Testing

Compiles against the 14.2 headers and libssh 0.11.5; a deliberately broken
copy fails at the changed identifiers. Built on `master` and run against
an OpenSSH 10.0 server, copying a file dated 2020-01-02 with `kfmclient
copy sftp://...`:

    installed 14.2 slave   copy dated 1970-01-01
    patched slave          copy dated 2020-01-02, as the source

The content was identical in both cases.

---

## PR 9 -- tdelibs: `fix/formfactor-dmi-chassis`

**Title:** `tdehw: take the form factor from the SMBIOS chassis type`

`TDERootSystemDevice::formFactor()` is a guess: Laptop if a backlight
device is already listed when the root device is classified, Desktop
otherwise. On a Dell Latitude 5430 -- a notebook, SMBIOS chassis type 10,
with an `intel_backlight` -- it reports Desktop. Anything keyed on it
treats the laptop as a desktop; tdepowersave hid every lid-close setting
because of it.

The firmware already says what the machine is, and the kernel exposes it
world-readable in `/sys/class/dmi/id/chassis_type`. Map it to Desktop,
Laptop or Server, grouping the types as systemd-hostnamed does (tablets,
convertibles and detachables count as laptops, having a battery and
usually a lid). Fall back to the backlight guess only where the firmware
says nothing useful.

The two consumers were checked: the hardware manager's properties dialog
already displays every value including Server, and tdepowersave tests for
Laptop. Nothing tests for Desktop, so a server newly reported as Server
loses nothing.

### Testing

Compiles against the 14.2 headers; a deliberately broken copy fails at
both marked lines. Run on `master`, with libtdehw built with and without
the change from the same tree, and the chassis type faked through a
bind mount over sysfs:

    chassis            before        after
    7  Tower           Desktop       Desktop
    10 Notebook        Desktop       Laptop
    23 Rack mount      Desktop       Server
    2  Unknown         Desktop       Desktop (backlight fallback)

---

## PR 10 -- libr: `fix/keep-relro-and-symbols`

**Title:** two commits -- `Keep section flags when copying, so the RELRO
segment survives` and `Leave a copied section's output offset at zero`

No TDE binary has a `GNU_RELRO` segment, though the linker is asked for
one, because `tdelfeditor` runs on every binary and library TDE builds,
and every file libr rewrites loses it:

    readelf -lW /opt/trinity/bin/konsole | grep -c GNU_RELRO    # 0
    readelf -lW /usr/bin/ls | grep -c GNU_RELRO                 # 1

libr creates each output section with the input's flags plus
`SEC_LINKER_CREATED`. bfd copies the input's program headers only while
every section inside a segment keeps its flags (`copy_private_bfd_data`),
and otherwise rebuilds them, dropping `PT_GNU_RELRO`
(`rewrite_elf_program_header`). objcopy over the same libbfd shows both
halves: a plain copy keeps RELRO; changing the flags of an in-segment
section drops it. The first commit passes the input's flags unchanged, as
objcopy does and as libr already did for `.ARM.attributes`.

The second fixes what the same test found: `setup_sections()` set each
section's `output_offset` to its address, which bfd adds a second time
when writing `.symtab`. Every static symbol in a rewritten file was wrong,
most exactly doubled, and gdb could not name the function at `$pc`.
`.dynsym` was unaffected, which is why linking never broke.

### Testing

Built from source against binutils 2.44, with stock libr as the control
that reproduces the loss. Over a stripped PIE, a `-z relro -z now` binary
with symbols, a shared library and a TDE binary carrying libr resources,
each cleared and written: every output keeps `GNU_RELRO`, matches its input
in program headers, sections, `.symtab` and `.dynsym` apart from the
written resource, reads its resources back, and runs or loads. Not run
through a full TDE package build, and not on armhf.

---

## PR 11 -- tdepowersave: `feat/netcfgd-profile`

**Title:** `feature: a per-scheme netcfgd network profile, detected not
linked`

A power scheme can name a netcfgd profile to switch to when it activates,
so a battery-saving scheme can also trim the network. netcfgd decides what
the profile does; tdepowersave only names which profile goes with which
scheme.

Nothing links netcfgd. `findExe("ncfg")` decides whether the feature
exists at all; `ncfg profile list` fills the combo and `ncfg profile set`
switches, run without a shell so a configured name cannot be interpreted.
The "Networking" page in the per-scheme toolbox appears only when ncfg is
found; otherwise it is removed and hidden, since TQToolBox's `removeItem()`
leaves the page drawn at the toolbox's corner. The choice is stored by profile name, so it survives the list
changing, and an unknown name falls back to not switching. Switching is
silent, since schemes flip on every AC/battery change; a failure is a text
line on the page, cleared on the next success.

Whether upstream wants an integration with one particular network tool is
upstream's call; it costs nothing on a machine without it.

### Testing

Verified on a live TDE 14.1.6 desktop: with ncfg present, switching to a
scheme armed with a profile changed `ncfg profile get` to that profile. The
commit applies alone to `master` and `r14.1.x`, and compiles on `master`
(its `r14.1.x` include names were corrected for `master` on 2026-11-12).
On `master` it was built, linked and run against TDE 14.2 on a nested
display, with ncfg absent (the page is hidden) and with a stand-in ncfg
(the page appears last in the toolbox).

---

## PR 12 -- tdepowersave: `feat/inhibit-toggle`

**Title:** `feature: a tray toggle to temporarily inhibit power management`

A checkable tray item, "Do Not Suspend or Lock the Screen", that while on
stops inactivity from suspending or dimming and makes closing the lid do
nothing. It gates at the action points -- `do_autosuspendWarn`,
`do_downDimm` and the lid-close branch of `handleLidEvent` -- rather than
tearing down timers, so the paths that would act just return.

Manual suspend and hibernate from the same menu and the power buttons still
work; a critical battery is deliberately left to act. Runtime only, so
"temporary" means until switched off or the session ends. A passive popup
confirms each toggle, since this is a deliberate click.

**Branch note:** developed on top of the docked-lid work, whose comment its
lid hunk was anchored on. The exported version is re-anchored on stock's
`// handle screen lock`; its added lines are identical to the original's.

### Testing

The lid-close half was verified on a live TDE 14.1.6 desktop: with the
toggle on, closing the lid neither locked nor suspended the machine. That
build also carried PR 4, so the panel itself still switched off. The
standalone commit compiles on `master`.

The idle half was run on `master` against TDE 14.2, on a nested display.
`/sys/power/state` was replaced by a scratch file in a mount namespace,
so that a suspend is only recorded. With a one-minute autosuspend, the
same build suspends after an idle minute when the toggle is off. With
"Do Not Suspend or Lock the Screen" checked from the tray menu, no
countdown appears and no suspend is attempted in 90 s idle.

---

## A review comment for PR 47, same file

Worth raising on `feat/idle-inhibition` while in `screen.cpp`. It adds
**74 space-indented lines to a file carrying 448 tab-indented ones**:

    PR 47 added lines       5 tab-indented,  74 space-indented
    screen.cpp on master  448 tab-indented,   10 space-indented

The logic reads sound -- `applyDPMSSettings()` returns early while
inhibited so scheme timeouts cannot overwrite the saved DPMS snapshot,
`setSchemeSettings()` is rerouted through it, and
`handleDCOPApplicationRemoved()` restores normal handling if kdesktop dies.
The one `setDPMSTimeouts()` call that bypasses the guard is in `_quit()`,
restoring defaults on exit, where unguarded is correct.

---

## PR 13 -- tdebase: `feat/konqueror-xds`

**Title:** `libkonq: accept X Direct Save drops`

A drag source that has no local file yet, such as an archive member or a
file on a remote host, can offer `XdndDirectSave0` (XDS). It then writes
the file itself once the file manager names a destination. File Roller
and Ark send it, and Dolphin, Thunar, PCManFM and Nautilus accept it.
Konqueror did not recognise the type: such a drop asked the source for
`text/uri-list`, got nothing, and saved nothing.

This handles protocol version 0 at the top of
`KonqOperations::doDrop()`, the drop path every libkonq view shares,
which is also where KDE 4's libkonq handled it. The name the source
proposes is read from the `XdndDirectSave0` property on the window that
owns `XdndSelection`. Only its last path component is kept, so the
source cannot choose the directory, and an existing file is not replaced
without asking. The destination's file URL is written back, and the
`XdndDirectSave0` target is converted through the drop event:

- `S`: the directory views are told about the new file.
- `F`: the drop falls through to the existing paths
  (`application/octet-stream`).
- `E`: a queued message box reports it, so the source is not left
  waiting for `XdndFinished` behind a dialog.

Only local directories are offered, as the specification's file URL
requires. No header changes.

### Testing

On `master`, against installed TDE 14.2 on a nested display, with a
minimal Xlib XDS source:

    unpatched           drop accepted, text/uri-list asked for, no file
    patched             source answers S, file saved in the directory
    name ../escape.txt  saved inside the directory, nothing above it
    source answers E    drop completes, message shown, no file
    source answers F    falls through to the ordinary drop paths

Not tested: the overwrite question, a real XDS source, and the
`r14.1.x` build, which carries the same change.

---

---

## PR 14 -- tdelibs: `fix/hotplug-rule-all-conditions`

**Title:** `tderandr: apply a hotplug rule only when all its conditions hold`

A hotplug rule says "if these outputs are connected and those are not,
apply this display profile". `applyHotplugRules()` scored each rule by
how many of its outputs were in the requested state and applied the
highest score, without requiring the others to hold. So a rule whose
conditions are false still wins whenever nothing scores higher:

- a single "docked" rule {internal connected, external connected} is
  applied after the external display is unplugged, because the internal
  output alone scores 1;
- a "laptop" rule {internal connected}, which holds, loses to a "docked"
  rule {internal connected, external connected, other disconnected} with
  one false condition, which scores 2.

The fix applies a rule only when every output it names is in the state
it asks for. Among those, the rule naming the most outputs still wins,
as before. An output that is not present at all counts as disconnected.
Rules covering every combination, which is the case the score was built
for, choose exactly as they did.

This one function is shared by `tdeinit_displayconfig` (at login),
`tderandrtray` (on each monitor change) and tdm (at the greeter), so
all three are fixed together. No header changes.

### Testing

The installed `tdeinit_displayconfig` was run against a private Xorg
using the dummy video driver, whose outputs report a real connection
state. The patched function was preloaded over the installed
`libtderandr`, so the same binary was the control:

    case                                  stock    patched
    one rule that holds                   docked   docked
    one rule that does not hold           none     none
    docked {D0 C, D1 C}, D1 unplugged     docked   none
    laptop {D0 C} vs docked 3 conditions  docked   laptop
    laptop/docked pair, unplugged         laptop   laptop
    laptop/docked pair, plugged           docked   docked
    docked {D0 C, D1 C}, plugged          docked   docked

Not tested: a real hotplug, which the dummy driver cannot unplug. The
`r14.1.x` twin carries the same change. It was syntax-compiled against
TDE 14.1.7's headers, with a planted error caught, but it has not been
run.

---

## PR 15 -- tdelibs: `fix/display-profile-output-bounds`

**Title:** `tderandr: do not index past the server's outputs when applying a profile`

A display profile maps its n-th screen to the n-th RandR output.
`applyDisplayConfiguration()`, `applyDisplayGamma()` and the DPMS loop
walked the profile's screens while indexing the server's output array,
with no bound. A profile saved with more outputs than the server now
has read past the array and crashed whatever applied it. That happens
with a dock's extra DP-MST outputs, another driver, or another machine.
The callers are `tdeinit_displayconfig` at login, `tderandrtray` on a
monitor change, and tdm's greeter.

Each loop now stops at the smaller of the two counts. The screens that
exist are applied as before, and the ones whose outputs are gone are
left out. No header changes. It is independent of PR 14 and applies
with or without it.

### Testing

Same setup as PR 14: the installed `tdeinit_displayconfig` on an Xorg
dummy-driver server with 16 outputs, with the patched file preloaded:

    20-screen profile    stock: SIGSEGV in applyDisplayConfiguration(),
                         called from applyHotplugRules()
                         patched: screen 0 applied, exit 0
    16-screen profile    applied the same before and after

The same file built unpatched still crashes, so the preload reproduces
stock. With PR 14 applied as well, all eight cases of the test pass.
The `r14.1.x` twin carries identical hunks. It was syntax-compiled
against TDE 14.1.7's headers, with a planted error caught, but it has
not been run.

---

## PR 16 -- tdelibs: `fix/randr-primary-output`

**Title:** `tderandr: report the RandR primary output as primary, not the others`

`readCurrentDisplayConfiguration()` set `is_primary` to false on the
output that `XRRGetOutputPrimary()` names, and to true on every other
active output. With a single output, the fallback after
`Q_ASSERT(primary_set)` marks that output primary anyway, which hides
the inversion. With two outputs, the Displays module ticks "primary" on
the wrong monitor. Saving that arrangement then records the wrong
output, and applying the profile makes it the real primary.

The fix sets `is_primary` only on the output RandR names. When no
primary is set at all, the existing fallback and
`ensureMonitorDataConsistency()` choose one as before. No header
changes. It is independent of PRs 14 and 15.

### Testing

A small program printed what `readCurrentDisplayConfiguration()`
reports, on an Xorg dummy-driver server with two outputs active. The
patched file was preloaded over the installed library:

    RandR primary    stock     patched
    DUMMY0           DUMMY1    DUMMY0
    DUMMY1           DUMMY0    DUMMY1

A lone output is reported as primary before and after. The Displays
module showed the inversion itself: with RandR's primary on DUMMY0, it
left "Use this device as the primary monitor" unticked for DUMMY0. The
`r14.1.x` twin carries identical hunks. It was syntax-compiled against
TDE 14.1.7's headers, with a planted error caught, but it has not been
run.

---

## PR 17 -- tdebase: `feat/displayconfig-mirror`

**Title:** `displayconfig: offer to mirror the primary monitor on another monitor`

The Displays module cannot mirror. Its layout rules keep any monitor
from overlapping another, so a projector, or a docked laptop's own
panel, can only extend the desktop. Pressing Apply on an arrangement
that was mirrored outside TDE also pulls it apart. libtderandr applies
overlapping outputs correctly. Only the module stands in the way.

This adds "Mirror the primary monitor onto this monitor" under the
existing primary and extend options. A mirror is a non-primary monitor
that is active and placed at the primary monitor's position, so profiles
need no new field:

- ticking the box moves the monitor there;
- unticking it places the monitor to the right of the primary;
- an arrangement that is already mirrored is shown with the box ticked.

The layout rules and dragging leave a mirror alone. Each monitor keeps
its own resolution, so a smaller one shows the top left of the
primary's image, as `xrandr` does with two outputs at one position.

### Testing

The module was built from this branch and run under `tdecmshell` on an
Xorg dummy-driver server. The primary was 1024x768 and the second
monitor 800x600 beside it. The confirmation was accepted, and the result
was read after its 15-second revert timer:

    case                               module    result
    already mirrored, Apply unchanged  stock     primary moved to +0+592,
                                                 screen 1024x1360
    side by side, tick the box         patched   both at +0+0, screen 1024x768
    already mirrored, Apply unchanged  patched   box shown ticked, both stay
                                                 at +0+0
    already mirrored, untick the box   patched   second monitor at +1024+0

Not tested: real monitors, and the `r14.1.x` build. That twin carries
identical hunks and was syntax-compiled against TDE 14.1.7's headers,
but it has not been run.

---

## PR 18 -- tdelibs: `fix/dcop-rejected-keeps-tdeinit`

**Title:** `tdecore: do not start tdeinit when dcopserver rejected the attach`

`TDEApplication::dcopFailure()` takes any failed DCOP attach to mean
that nothing is running, and `startKdeinit()` runs `tdeinit --suicide`.
But an attach also fails when a dcopserver is running and refuses the
connection. That happens to any program started without
`XDG_RUNTIME_DIR`: libICE then reads `~/.ICEauthority` instead of the
session's cookies. The new tdeinit finds the session's tdeinit
answering, tells it to terminate, which ends the session's tdelauncher
too, and binds the sockets itself. Its own tdelauncher is rejected in
the same way, and it exits, leaving both sockets refusing connections.
From then on every launch fails with "TDELauncher cannot be reached by
DCOP", while kded and dcopserver carry on. On our machine a kdialog
run through `sudo -u user env DISPLAY= HOME= PATH=` did this to a live
session.

A tdeinit started while a dcopserver is listening cannot help: its own
dcopserver finds the running one and exits. So `startKdeinit()` now
connects to the server address the process would attach to, and starts
nothing if a server is listening there. A missing server, or a dead
socket left by one, still starts tdeinit as before. No header changes.

### Testing

A session on a nested display with a private home, `/tmp` and DCOP.
`kdialog` was run once with the session's environment and once without
`XDG_RUNTIME_DIR`, with `startKdeinit()` preloaded from the branch under
test:

    startKdeinit()     no session yet     kdialog rejected
    installed          tdeinit started    both sockets refuse,
                                          tdelauncher gone from DCOP
    stock master       tdeinit started    the same
    this branch        tdeinit started    session keeps its tdeinit
                                          and tdelauncher

The `r14.1.x` twin carries identical added lines. It compiles against TDE
14.1.7's headers and has not been run.

---

## PR 19 -- tdemultimedia: `feat/kmix-refresh`

**Title:** `kmix: follow controls and cards that come and go`

KMix reads the controls of a card once, when it opens it, and looks for
cards once, when it starts. A control made later (an ALSA softvol makes
its own when it is first played through) or a USB card plugged in shows
only after a restart. An unplugged card stays on the screen, and using one
of its sliders reads freed memory, because closing the card deleted the
MixDevices they point to.

The first commit makes KMix open each card once and free what that takes.
The second adds `MixerMonitor`, which compares the controls whenever ALSA
sends an event and looks for new cards every five seconds. KMix and the
panel applet then drop their sliders, the list of mixers is updated, and
they create them again. It waits while a menu, the tray icon's slider or a
modal dialog is open.

Things to know when reviewing:

- The default card used to be open twice, and the leaked second copy was
  what answered to `Mixer0` on DCOP. The one Mixer now has both names,
  `Mixer0` (the handbook) and `Mixer-1` (the R14.0.9 release notes).
- Controls are stored by position in `kmixrc`, and a new one can shift the
  others. While KMix runs they are matched by name, so a master channel
  chosen by the user and the hidden, split and shortcut settings stay with
  their control. A default master is chosen anew, as a restart does.
- Only ALSA can list its devices, so only ALSA cards are looked for. The
  OSS and Sun changes just avoid closing a descriptor twice.

This covers what #52 and `feat/kmix/mixer-detection` set out to do for
cards, and adds controls.

### Testing

KMix, the applet and kmixctrl were run on a nested display with an ALSA
control plugin standing in for the cards: controls added, removed and
changed, cards plugged in, unplugged and plugged in again, the last card
removed, and a change under an open menu. All pass, also when built with
AddressSanitizer, which reports the use after free in the code before.

The installed package was also run on real kernel cards: `snd-dummy`,
unplugged and plugged in again through sysfs.

Not tested: a USB card pulled out by hand. The `r14.1.x` twin carries identical hunks
and passes the same checks on TDE 14.1.7.

---

## PR 20 -- tdemultimedia: `feat/kmix-soft-mute`

**Title:** `kmix: mute controls that have a volume but no switch`

Submit after PR 19, on which it is stacked.

Muting a control that has no switch, such as an ALSA softvol, did nothing,
while the tray icon and DCOP showed it as muted. Only the slider in the
window offered no mute.

Such a control is now muted by setting its volume to the minimum. KMix
keeps the level and shows it, and raising the volume elsewhere ends the
mute. Its light is amber instead of green, since other mixers will show the
volume at zero. The card stays silent when KMix quits or crashes, so the level is
written to `kmixctrlrc` first. `kmixctrl --save` then stores that level and
not zero.

A minimum above -40 dB can still be heard, and there KMix offers no mute,
in the tray menu and DCOP either. The limit is not "reported as mute",
because a softvol is silent at its minimum and reports -51 dB.

### Testing

With the same plugin as PR 19: mute and unmute with two different channel
levels, a level changed while muted, raised and lowered from outside, a
control with a switch, one that is audible at its minimum, controls added
while muted, KMix killed while muted, and `kmixctrl --save` and
`--restore`. All pass, also with AddressSanitizer. The `r14.1.x` twin
passes them on TDE 14.1.7.

---

## PR 21 -- tdemultimedia: `fix/kmix-master-setting`

**Title:** `kmix: remember the master channel the user has chosen`

"Select Master Channel" wrote `UseDefaultMaster` to the default group of
`kmixrc`. Since 2cc6752c KMix reads it from `[General]`, so it always found
the default there and forgot the chosen channel at every start.

The dialog now uses `KMixSettings` too, and the channel is stored at once
instead of when KMix quits. Independent of PRs 19 and 20.

### Testing

Choosing a channel in the dialog and restarting KMix: before, the first
channel is the master again; after, the chosen one. The `r14.1.x` twin was
resolved by hand, since that branch still says `kapp`, and passes on 14.1.7.

---

## PR 22 -- tdenetwork: `fix/lisa-detach-stdio`

**Title:** `lisa: let go of the standard streams once running`

`lisa` and `reslisa` fork and call `setsid()`, but keep the stdin, stdout
and stderr they were started with. Whatever reads the output of the script
that starts them then waits until they exit. On two machines a package
upgrade restarted lisa from its postinst, and the package manager, reading
that script's output through a pipe, hung for an hour after the last
package was installed. apt itself waits only for dpkg, so it does not show
this.

Both now point the three streams at `/dev/null` after their greeting, as
`daemon(3)` does.

### Testing

lisa and reslisa were built from each branch and started with their stdout
on a pipe, in a user, network and PID namespace. With this change the pipe
closes once they run, on `master` and on `r14.1.x`. Before it, it stays open
until they are ended.

---

## PR 23 -- tdebase: `fix/twin-shadow-cache-size`

**Title:** `twin: cache the opacity of the shadow, not of the window`

twin caches the opacity of a window's shadow as one `double` for every pixel
of the window and its shadow, for the active and for the inactive state. The
shadow itself is a rim a few pixels wide. A window of 3434x1370 took 38 MB for
each, and on a desktop with some thirty windows this was 249 MB of twin's 288
MB heap.

Only the exposed rectangles are cached now, one after the other in the order
both readers already walk them.

### Testing

twin built from `master` with and without the change, on an Xvfb with shadows
on for active and inactive windows. With six windows of 1200x700 it takes 4 MB
more than with none, where it took 80 MB. Screenshots after opening them,
changing the focus, moving and resizing are the same to the pixel. The
`r14.1.x` twin has the same changed lines and compiles against 14.1.7's headers.

---

## PR 24 -- tdebase: `fix/tdekbdledsync-event-queue`

**Title:** `tdekbdledsync: read the events it asks for`

`tdekbdledsync` selects XKB state events, but polls the state and never reads
one. Xlib queues them, so every press of a modifier key or mouse button takes
memory that is not given back while the X server lasts. After ten days of use
the process, which is setuid root, held 158 MB.

The events are now discarded once the state has been read.

### Testing

On an Xvfb with the keyboard and the console faked: over 60000 presses of
Shift the heap grew from 9140 KB to 35408 KB, and now stays at 692 KB. The
`r14.1.x` twin has the same changed lines and compiles against 14.1.7's headers.

---

## PR 25 -- tdebase: `fix/kicker-icon-geometry-gone`

**Title:** `kicker: leave the icon geometry of a window that is gone`

The taskbar removes `_NET_WM_ICON_GEOMETRY` from a window that leaves it. One
that was closed is mostly destroyed by then, and the X server answers with a
BadWindow error, which puts four lines in `.xsession-errors` for nearly every
window closed.

The geometry is now forgotten when `TWinModule` no longer knows the window. A
window that is still there and only asks to be left out of the taskbar has it
removed as before.

### Testing

twin and kicker on an Xvfb, with twelve windows killed, ended and closed in
turn: twelve errors before, none after. Setting `_NET_WM_STATE_SKIP_TASKBAR`
on a window still removes its geometry. The `r14.1.x` twin has the same
changed lines and compiles against 14.1.7's headers.

---

## PR 26 -- tdebase: `fix/systemdirnotify-log-noise`

**Title:** `systemdirnotify: no line in the log for every change of a directory`

kded printed a line each time a program announced a change to a directory:
67814 times in ten days on one desktop.

The line came with d41f5217 in 2012, to delay what follows it against a race
suspected in bug 760. It delays nothing, since `init()` returns right after it.
It did help then, because its braces were missing: `init()` always returned
and the module did nothing. bac7ea9a added the braces in 2013, and the module
has worked since.

### Testing

Compiled, on `master` and on `r14.1.x`.

---

## PR 27 -- tdebase: `fix/kdesktop-trim-after-render`

**Title:** `kdesktop: give back the memory a background took to draw`

Drawing a background takes several images of the size of the screen. kdesktop
frees them, but glibc raises its threshold for returning memory when large
blocks are freed, and keeps tens of megabytes until the next background. On
one desktop 57 of kdesktop's 65 MB were that, after ten days.

`malloc_trim()` is now called once the renderer is cleaned up, where the C
library is glibc.

### Testing

On an Xvfb of 3440x1440, with the background changed once: kdesktop keeps 8 MB
where it kept 37. The `r14.1.x` twin has the same changed lines and compiles
against 14.1.7's headers.

---

## PR 28 -- tqt: `fix/xim-close-on-last-context`

**Title:** `Close the X input method when its last context is gone`

When the last window that had the focus closes, TQt forgets the X input method
without closing it, and opens another for the next window. A comment says that
`XCloseIM()` read freed memory, and that a small leak was preferred. The input
method holds libX11's compose table today, about 415 KB in a UTF-8 locale, and
it is lost again each time. A `tdeio_uiserver` running for eight days held 42.

`XCloseIM()` is now called, after the last context has been destroyed.
`close_xim()` is left alone, since Xlib is destroying the input method itself
when that is called.

### Testing

A program that opens and closes 60 dialogs grew from 2.6 to 27 MB, and now stays
at 2.6. valgrind reports no invalid access over the same 60. A character
composed with Multi_key is typed right in the first and in the last dialog,
also with `uim-xim` as the XIM server. The `r14.1.x` twin has the same changed
lines and was not compiled.
