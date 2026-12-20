# tde

Repairing the ageing Trinity Desktop software this workstation runs, one
package at a time. The first target is **TDEPowersave** and the screen
locking it drives.

The product of this project is **patches to upstream TDE**, plus this file.
It builds nothing of its own.

## Where this stands (2026-12-20)

All work is committed and pushed. The patches are in `patch/`, and the
PR text is in `pr-descriptions.md` (PRs 1 to 28). None is submitted
upstream. PRs 1 to 22 are installed on acemagic-s1 and funklapthai; `ml350g6-01`
runs stock TDE 14.2 preview until just before its next reboot.

The latest work is what a session of ten days showed on the ml350: twin and
tdekbdledsync holding some 400 MB for nothing, TQt losing an input method with
every dialog, and the log filling with lines that meant nothing (findings 6
and 19 to 23).

What is open, and what each waits on:

- **Submitting upstream:** Gitea access. The holder signed off on
  PRs 1 to 22 on 2026-12-17; 23 to 28 wait for that too. `make patches`
  says whether they still apply.
- **Installing on the ml350:** its next reboot (*Our own builds of
  Trinity packages*).
- **The holder's decisions:** finding 3, the lock layer (see *Open
  questions*), and the panel-off questions under *Switching off the
  internal panel*.
- **Hardware:** the lid paths and finding 8 end to end need a
  laptop with an external display; the two laptops in `~/claude`'s
  `hardware-inventory.md` are not in use yet (holder, 2026-12-10).
  ConsoleKit2 needs a machine that runs it.

## Scope and layout

    README.md           what the fixes are worth, for a reader new to TDE
    project.md          this file -- authoritative over the code
    code-style.md       copied from the global source
    Makefile            upstream / style / hooks; there is nothing to compile
    package/            our builds of Trinity packages, for debrepo
    tool/               the shared style gate and git hooks
    tdebase/            upstream clone, not tracked here
    tdepowersave/       upstream clone, not tracked here
    tdelibs/            upstream clone, not tracked here
    libr/               upstream clone, not tracked here
    tdenetwork/         upstream clone, not tracked here (lisa)
    tdemultimedia/      upstream clone, not tracked here (kmix)
    tqt/                upstream clone, not tracked here

**A bare `make` prints the targets and does nothing else.** There is no
software here for an `all` to build -- the patches are built inside the
upstream clones, by the recipe under *Building* -- so the default is
`help`, which is the one target that is safe to type without knowing
the tree: `upstream` reaches the network, `style` runs the gate, and
`hooks` writes into `.git/hooks`.

A TQt3 control-centre module and tray for netcfgd were written during this
work and live in **netcfgd's** tree, at `adapter/netcfgd-tde/`, packaged as
`netcfgd-trinity`. They are recorded there rather than here because they
are netcfgd's software; the pointer is here because a reader of this file
would otherwise not know a TDE front end exists. `doc/tde-integration.md`
in that tree carries why it is a second front end rather than the Qt one
repackaged.

The two clones are fetched with `make upstream` and are ignored by git.
They are separate upstream repositories, not one -- verified by their root
commits (`be4fc77c` for tdepowersave, `4aed2c82` for tdebase) and their
distinct remotes under `https://mirror.git.trinitydesktop.org/gitea/TDE/`. TDE
splits its modules the way KDE 3 did, so there is no monorepo to work in.

### Use `mirror.git.trinitydesktop.org`, not `scm.`

Despite the names, **`mirror.git` is the live instance and `scm.` lags.**
Upstream's own README names `mirror.git` as the collaboration tool, and it
is the only one that works. Measured 2026-09-06:

    heads served      tdebase   tdepowersave
    scm.                   29              5
    mirror.git.            34              5

The five tdebase branches `scm.` was missing were the five newest pull
requests -- and `master` and `r14.1.x` were behind on it as well, by eleven
non-translation commits including the konsole `Screen` class rename. So a
clone from `scm.` is not merely short of topic branches; its mainline is
stale, and findings taken against it are findings against the wrong tree.
Both bugs below were re-verified against `mirror.git` after this was found.

The API is at `mirror.git.trinitydesktop.org/gitea/api/v1`. Its pull
endpoints work there and 404 on `scm.`, which is what made the difference
visible.

## How we work with upstream

**Reuse. Patch rather than fork, and fork only where the change is
fundamental or so opinionated that upstream would reasonably refuse it.**
Set by the copyright holder 2026-09-06.

**Develop on `master`, backport to `r14.1.x`.** Also set 2026-09-06, and it
applies per repository since there are two.

**Upstream's conventions govern upstream's code.** Set by the copyright
holder 2026-10-07: TDE is an upstream project, so where its guidelines and
the private-project guidelines conflict, TDE's win. That is a precedence
rule, and for everything this project sends upstream it outranks the stack
in `~/.claude/CLAUDE.md`.

`code-style.md` already draws the line for style -- a patch follows TDE's
`camelCase`, brace style and header layout, because a patch that reformats
the code around it is one nobody can review. What the rule adds is that the
same answer holds beyond style: commit-message shape, file naming, build
conventions and the ASCII rule stop at the patch boundary too. What stays
ours is what upstream never sees -- `project.md`, `code-style.md`, the
`Makefile`, the `tool/` copies and the probes under `test/`. The gate is
already built to that line: the clones are excluded by name in
`.style-gate.toml`, and a `.patch` body matches neither suffix table, so it
cannot read upstream code even when the clones are present.

The branch layout is the same trap in both repos and is worth stating
because getting it wrong makes a divergence look like new work:

- The `r14.1.6` tag we run is an ancestor of **`r14.1.x`**, the stable line.
- It is **not** an ancestor of `master`, the development line.
- They diverged long ago -- tdepowersave at `609098f`, 2023-04-16.

So `git log r14.1.6..origin/master` lists the divergence, not upstream
progress. Ask `r14.1.6..origin/r14.1.x` for that. This was got wrong once
here, and the wrong reading said "45 new commits" when the true answer for
tdepowersave is zero.

## Hosting: there is nothing on GitHub to fork

**TDE has no presence on GitHub.** Measured 2026-09-06 -- `api.github.com/orgs/`
returns 404 for `TDE`, `trinitydesktop`, `TrinityDesktopEnvironment` and
`trinity-desktop`, and a repository search finds no upstream mirror:

    search "tdebase"        1 hit    OpenMandrivaAssociation/trinity-tdebase
    search "tdepowersave"   1 hit    OpenMandrivaAssociation/trinity-tdepowersave
    search "tdelibs"        4 hits   distro packaging and one 2016 personal fork

The OpenMandriva repositories are RPM packaging -- a `.spec`, an rpmlintrc
and four PAM files, no upstream source and no shared history. Forking one
would advertise a link to a packaging repository, not to TDE.

So a GitHub fork **cannot** express the relationship, because GitHub's fork
metadata only exists between two repositories on GitHub. Three things do
express it, and they are not exclusive:

- **Fork on TDE's own Gitea**, `mirror.git.trinitydesktop.org`. This is the
  real one: it is where the fork button, the pull requests and the reviewers
  are, and it is what upstream's README asks for. A patch we intend to land
  goes here regardless of what else we do.
- **Push a mirror to a personal GitHub account.** `git push --mirror` into an
  empty repository carries the entire upstream history, so `git log`, blame
  and "N commits ahead" all read correctly and the ancestry is obvious to
  anyone who looks. GitHub will not print the word "fork" above it, and no
  arrangement short of upstream being on GitHub will.
- **Keep the patches here as a series**, which is what this project already
  is. The link is then stated rather than inferred, and nothing has to be
  mirrored at all.

Undecided, and it is the copyright holder's call. Nothing here depends on
it: patches are written against the clones either way.

## The machines these measurements come from

**Until 2026-10-02: a Dell Latitude 5430**, Intel Alder Lake-UP3 Iris
Xe, internal panel `eDP-1`, USB-C DisplayPort outputs `DP-1` and `DP-2`.
Debian 13 with systemd, TDE `4:14.1.6-0debian13.0.0+0` from
`mirror.ppa.trinitydesktop.org`, 112 packages, prefix `/opt/trinity`.
Measured 2026-09-06. Every finding below that says "this machine" before
that date means the Dell, and so does every lid and docked result. The
Dell has been retired.

**Since then: `ml350g6-01`, an HP ProLiant ML350 G6.** It is a tower
(DMI chassis type 7) with no lid and no battery, and one output, `DP-0`.
It runs Devuan 6 (excalibur) with **elogind 255.17 rather than systemd**,
and **stock TDE 14.2 preview** from `trinity-testing`. None of the
patches are installed. Measured 2026-11-12. Three things follow:

- **The tdepowersave lid work cannot be exercised here at all.** There
  is no lid switch to close. The tdebase fixes can be, and the faults
  they fix are live: session `c1` reports `Class=greeter`, and
  `/tmp/tdesocket-global` is `root 0755`. So finding 2 holds under
  elogind as well as systemd. elogind exposes no `CanLock` property, so
  the session class is the only check (`tool/verify-fixes.sh` now says
  so).
- **The running desktop is `master`, not `r14.1.x`.** The preview
  version numbers are `git describe` counts from `r14.1.0`. tdebase
  `pre928` is `12c6ceb8` (2026-09-08) and tdepowersave `pre78` is
  `55d2144` (2026-08-26). Every master series applies to both commits as
  well as to today's `master`. That inverts *Building* below: the master
  twins are the ones that could be tested here, once headers exist.
- **No TDE development headers are installed**, so nothing links yet.
  Compiling does work, from headers fetched into scratch: see *Compiling
  against TDE 14.2 without installing anything*.
  `/` has 4.3 GB free and `/home` 20 GB, and a tdebase build would press
  either.

## Confirmed findings

Each carries the command that produced it, so it can be re-taken.

### 1. kdesktop_lock cannot create its control socket -- FIXED

**Fixed 2026-09-06** on `fix/lock-fifo-per-user` (master) and
`fix/lock-fifo-per-user-r141x` (stable, built and tested). Not yet
submitted upstream. The diagnosis below stands as the record of the fault.
On 2026-11-13 the `master` fix was also built and run against TDE 14.2,
with the installed locker as the control (*The lock FIFO fix, built and
run on master*).

The FIFOs now come from `TDEGlobal::dirs()->saveLocation("socket")`, the
per-user per-host socket resource tdelibs creates mode 0700, and both are
created 0600. `mknod` failures are reported with their errno, `EEXIST` is
treated as the success it is, and the process-wide `umask(0)` is restored.

**A shared directory was the wrong home regardless of permissions**, and
this is why the fix moves the path rather than loosening the mode. The
inbound FIFO accepts commands that dismiss the unlock dialog and display
arbitrary text (`processInputPipeCommand`, cases `C`, `T`, `E`/`W`/`I`/`K`),
and the outbound one carries the PIN the user has typed
(`lockprocess.cpp:2818`). Making the shared directory world-writable so
each user could create their own nodes would let any local user pre-create
another user's control socket, drive their lock screen and read their PIN.
That is a worse fault than the one being repaired.

**Nothing in tdebase reads these FIFOs**, and no binary on this machine
other than `kdesktop_lock` mentions them -- it is an extension point for
external interactive-logon modules with no in-tree client. A privileged
helper running as root still reaches them; a module running as another user
no longer can, which is the intended loss.

`test/lock-fifo/` proves it against the unpatched build as a control: both
start from a directory proven empty, the unpatched case reaches the same
code and fails there, the patched case creates both FIFOs and prints no
warning. Two earlier versions of that test proved nothing -- one ran the
system binary because `kdesktop` resolves the helper with
`TDEStandardDirs::findExe()` regardless of `PATH`, and one measured FIFOs
left by a previous run. Both are recorded in its README.

#### The fault as found: a socket directory the user cannot write



`/tmp/tdesocket-global` is created at boot by tdm as `root:root 0755`. The
lock helper runs as the user and cannot write into it:

    $ touch /tmp/tdesocket-global/probe-$$
    touch: cannot touch '...': Permission denied            exit=1
    $ touch /tmp/tdesocket-nabbe/probe-$$                    # positive control
    (succeeds)

83 failures in one session (`grep -c kdesktoplockcontrol ~/.xsession-errors`),
each printing that interactive logon modules may not work. That socket is
the channel the unlock dialog's plugin modules use.

The code is wrong independently of the permissions, and is unchanged on
both `r14.1.x` and `master`:

    kdesktop/lock/lockprocess.h:43    #define FIFO_DIR "/tmp/tdesocket-global"
    kdesktop/lock/lockprocess.cpp:3007        mkdir(FIFO_DIR,0644);
    kdesktop/lock/lockprocess.cpp:3008        mknod(fifo_file, ...);

`mkdir` with `0644` makes a directory with no execute bit, which is
unusable even when it wins the race; `mknod`'s return is never read, so the
failure is noticed only indirectly at line 3025. The directory is shared
with root-owned `tsak` and `tdm` (`tsak/main.cpp:47`,
`tdm/kfrontend/kgreeter.cpp:108`), which is why it exists as root before
the user's helper gets there.

**No branch in tdebase fixes this** -- swept every remote branch.

### 2. tdm registers the user's session as a greeter -- FIXED

**Fixed 2026-09-06** on `fix/tdm-session-class` (master) and
`fix/tdm-session-class-r141x` (stable). Compiles clean; **not runtime
tested**, because verifying it requires a fresh login through tdm and this
machine's session cannot be restarted. Not yet submitted upstream.

The misplaced value is dropped from the authentication path and
`XDG_SESSION_CLASS=user` is set immediately before `pam_open_session()`,
in the block whose existing comment already reads "the greeter is gone by
now". The result of `pam_putenv()` is read rather than discarded, as the
original line discarded it.

**The mechanism is no longer an inference.** It was recorded here as
unverified; systemd's own source settles it, in
`src/login/logind-session.h`:

    /* Which session classes have a lock screen concept? */
    #define SESSION_CLASS_CAN_LOCK(class) \
            (IN_SET((class), SESSION_USER, SESSION_USER_EARLY))

`SESSION_GREETER` is excluded there and in `SESSION_CLASS_CAN_STOP_ON_IDLE`,
and those two are the entire difference -- `CAN_IDLE`, `CAN_DISPLAY`,
`CAN_TAKE_DEVICE` and `CAN_CHANGE_TYPE` all admit a greeter already. So the
fix restores lockability and stop-on-idle and changes nothing else. The
`CanLock` property is `SD_BUS_VTABLE_PROPERTY_CONST`, which is why nothing
can correct this at runtime.

**Structural evidence that the line was simply misplaced:** the tdm backend
has exactly one `pam_start()`, one `pam_open_session()` and one
`pam_close_session()`. The greeter has no PAM session of its own, so the
only session that value ever reached was the user's. It also cannot have
worked as intended, because pam_systemd acts in the session phase rather
than the authentication phase.

**A build that proved nothing, kept as a warning.** The first build of this
fix produced a `tdm` binary containing no `XDG_SESSION_CLASS` string at
all, because `WITH_PAM` defaults off and the whole `#ifdef USE_PAM` block
was skipped -- the change was never compiled. `make` exited 0 throughout.
Rebuilt with `-DWITH_PAM=ON`, the object carries `XDG_SESSION_CLASS=user`
and the binary carries zero occurrences of `=greeter`, against the system
binary which carries it. Check the artifact, not the exit status.

#### The fault as found: a user session registered as a greeter



    $ loginctl show-session c1
    Service=tdm-trinity  Type=x11  Class=greeter  LockedHint=no
    $ busctl introspect org.freedesktop.login1 /org/freedesktop/login1/session/c1
    .CanLock    property b  false  const

`XDG_SESSION_CLASS` appears **exactly once in the whole tdebase tree**:

    tdm/backend/client.c:399    pam_putenv( pamh, "XDG_SESSION_CLASS=greeter" );

It is set inside `doPAMAuth()`, which is called at `:567` and `:795` to
authenticate **the user**, and the same `pamh` reaches `pam_open_session()`
at `:1436` with nothing resetting it. So pam_systemd registers the
logged-in session as a login greeter.

`CanLock` is a `const` property, fixed at session creation, so nothing can
correct this at runtime. **Any locking built on logind is blocked until
this is fixed** -- `loginctl lock-session`, the `Lock`/`Unlock` signals and
`SetLockedHint` all hang off that session.

Present identically on `r14.1.x` and `master`.

*Not verified:* that logind gates `CanLock` on `class == user`. The
observation is measured; the mechanism is read from behaviour, not from
systemd's source.

### 3. tdepowersave's lock layer is 2006-vintage, and upstream has not moved

`screen::lockScreen()` calls DCOP `kdesktop KScreensaverIface lock`, falling
back to `xscreensaver-command -lock`, `gnome-screensaver-command --lock`,
then `xlock`. Supporting hacks: `forceDPMSOff()` shells out to
`xset dpms force off`, and `fakeShiftKeyEvent()` fakes keycode 62 through
XTest `timeToFakeKeyAfterLock` ms after locking, purely to raise the unlock
dialog.

    src/screen.cpp:473  DCOP lock        :715  xset dpms force off
    src/screen.cpp:745  XTestFakeKeyEvent(dpy, 62, ...)

**`master`'s `screen.cpp` differs from `r14.1.6`'s by two lines** -- one
`#include` rename and one comment. Every line above is current upstream.

### 4. The lid inhibitor defeats logind's docked handling -- FIXED

**Fixed 2026-09-06** on `feat/lid-docked` (master) and
`feat/lid-docked-r141x` (stable, built and tested). Not submitted upstream.

`screen::externalDisplayConnected()` asks RandR whether any connector other
than the built-in panel is connected, and `handleLidEvent()` skips the
lid-close response when it says yes. `ignoreLidCloseWhenDocked` defaults
to true, matching logind's own `HandleLidSwitchDocked=ignore` -- the
default tdepowersave's block inhibitor currently prevents the system from
ever reaching.

**As first written it guarded only the action branch**, on the reasoning
that a lock was a separate concern the way logind separates
`HandleLidSwitch` from session locking. That was wrong for a single
setting whose whole promise is that a docked session stays usable: a
machine with no configured lid-close action -- the common case, where
closing the lid just locks -- still locked on every lid close while
docked. Fixed in `+lidfix3`, recorded below.

It calls `XRRGetScreenResourcesCurrent` rather than
`XRRGetScreenResources` deliberately: the latter forces a DDC probe of
every connector, which is slow and is the last kind of traffic to generate
from a lid event, particularly on a machine with a display fault under
investigation.

The panel is identified by name -- `eDP`, `LVDS`, `DSI` -- which is the
convention every driver follows and the same test other desktops use.

`test/docked-detect/` links **the object the real build produced** rather
than reimplementing the query, so the test cannot drift from the code:

    :0   eDP-1 connected, laptop panel only     ->  false
    :9   Xvfb, sole output named "screen"       ->  true

The two disagree, which is what makes the result mean anything. What it
does not cover is stated in its README: Xvfb's output stands in for *a name
that is not a panel*, so the RandR query and the name matching are
exercised and a real hotplug, a real DisplayPort connector and the lid
event itself are not.

#### The guard skipped the lock and DPMS-off paths -- FIXED (+lidfix3)

**Fixed 2026-09-17**, and confirmed by the copyright holder closing the
lid docked: it no longer locks. On `feat/lid-docked` (master) and
`feat/lid-docked-r141x`, with `feat/lid-panel-off` rebased onto each so
both feature branches carry it; built as `tdepowersave-trinity +lidfix3`
and installed.

`handleLidEvent()` checked `ignoreLidCloseWhenDocked && externalDisplayConnected()`
only inside the branch that handles a configured action, so the lock and
`forceDpmsOffOnLidClose` in the other branch ran regardless. The wiring
was the proof: a lock is exactly the exit the guard did not reach. The fix
hoists the guard above both branches, so docked-and-ignore means no lock,
no DPMS-off and no action.

**The single flag then became two, on the copyright holder's design
call.** `ignoreLidCloseWhenDocked` coupled the lock and the action, which
tdepowersave keeps separate everywhere else, and had no UI. It is replaced
by `lockOnLidCloseWhenDocked` and `performLidActionWhenDocked`, both
defaulting off (so the behaviour above is the default), each a checkbox in
the configure dialog -- the lock one in Lock Screen, the action one in
Button Events beside "Lid close Button:". The model is two plain toggles
rather than a mirror of logind's docked/external-power/normal triplet: the
holder noted logind is a systemd interface tdepowersave must outlive, and
this is the only machine here with systemd. `+lidfix4`.

**And the checkboxes were invisible until a second bug was found -- see
finding 9.** The dialog hid every lid option on this hardware because TDE
reports the form factor as Desktop. `+lidfix5` gates them on the lid
switch instead; `+lidfix6` moved the action checkbox to Button Events.
`+lidfix7` then made lock-on-lid a three-state combo (do not lock /
unless docked / even when docked) rather than two checkboxes that could
express a nonsense fourth state, and moved the lid button to the foot of
the Button Events list beside its action checkbox.


Runtime only for the confirmation: the `kdDebug` trace that would show the
branch taken is stripped by `-DNDEBUG`, established by a positive control
(the old build lacks its own old trace string too), so `strings` cannot
see the change either way. What was verified mechanically is that the
edited `tdepowersave.cpp` was the file compiled into the shipped object;
that the docked session no longer locks is the copyright holder's
observation, which is the only instrument that reaches it.

#### The fault as found: a standing block on handle-lid-switch



    $ systemd-inhibit --list
    TDEPowersave ... handle-lid-switch ... block

A `block` inhibitor, so logind's default `HandleLidSwitchDocked=ignore`
never applies -- and tdepowersave has no concept of "docked". Closing the
lid with an external display attached runs the full lid-close action.

### 5. tdepowersave has no RandR awareness at all -- addressed by the lid series

True of stock tdepowersave. The lid series gives it what the lid needs:
whether an external display is connected (finding 4) and which output is
the internal panel (*Switching off the internal panel*). Display policy
across monitor changes belongs to TDE's display profiles (finding 8),
not to tdepowersave.


`grep -rn -i 'randr\|XRR\|RRScreenChange' src/` returns nothing. A display
hotplug reaches it only as TDE hardware-device events; on a `Backlight`
event it queues `checkBrightness()` behind a 50 ms `singleShot`
(`src/hardware.cpp:198`, `:328`).

### 6. X BadWindow noise, not tied to locking -- FIXED in part, explained

**The requester is whoever keeps track of other programs' windows, found
2026-12-20.** `.xsession-errors` of this boot held 1621 errors, and the two
requests below are nearly all of them.

- **`DeleteProperty` (755) is kicker.** The taskbar removed
  `_NET_WM_ICON_GEOMETRY` from each window that left it, also when it left
  because it was closed. Reproduced by `test/kicker-badwindow`: twelve windows
  closed, twelve errors. **Fixed** on `fix/kicker-icon-geometry-gone` (PR 25):
  the geometry is forgotten when `TWinModule` no longer knows the window. One
  that only asks to be left out of the taskbar has it removed as before.
- **`GetProperty` (783) is most likely a race, and harmless.** Every program
  with a `TWinModule` reads a window's properties again when they change, and
  twin changes several as a window closes. A window that is unmapped and
  destroyed at once, as popups are, is gone before the answer: twenty such
  windows gave kicker nine errors. Several programs do it at the same moment,
  which would be why the lines of two of them are mixed in the log. No order
  of requests avoids it, only an error handler would, so it is left alone.

The runs of 2026-11 below saw none, though kicker was among the programs run.
Why was not looked into. What was measured then follows.


On the Dell: 566 in one session, opcodes 20 `GetProperty` (459), 19
`DeleteProperty` (101), 2 `ChangeWindowAttributes` (78) and 3
`GetWindowAttributes` (6), in bursts coinciding with the lock warnings.

**On `ml350g6-01` (2026-11-12) the coincidence does not hold.** The log
held 5629 BadWindow errors since boot on 2026-09-12, and **no** lock-socket
warnings, so the errors happen without the lock failure they were seen
beside. By opcode: 20 `GetProperty` 3248, 19 `DeleteProperty` 1472,
15 `QueryTree` 856, 2 `ChangeWindowAttributes` 48, 18 `ChangeProperty` 5.
The shape matches the Dell's: property traffic on windows that have
already gone. `.xsession-errors` does not say which process emits them,
so the next measurement is per process, not another count.

**Whose windows they are, measured read-only.** An X resource id carries
its creating client's base in the high bits (`id & ~0x1fffff`, Xorg's
default with 256 clients). Grouping the 5594 logged ids by base, and
naming each base from `xwininfo -root -tree`, gives 68 clients. The
largest named ones are konsole instances (968, 418, 264 and 77 errors),
`kded`'s KWrited window (725), and clients that have since exited (1446
on the largest base). So the requests go to short-lived windows --
popups, tooltips, menus -- of ordinary TDE programs, after they are
gone. The text of the error is TQt's own handler's, so the requester is
a TQt program too. That narrows the search to whatever watches other
programs' windows (the taskbar, the system tray, klipper), but owners
cannot name the requester. That still wants a per-process trace, which
means instrumenting the live session. Cause not established.

**A nested session did not reproduce it (2026-11-13), and that narrows
it.** Each program ran as its own process on Xvfb `:9`, with stderr to
its own file, in a PID namespace:

- twin, kicker, klipper, kdesktop, kaccess, knotify, kmix, tdepowersave,
  konqueror and konsole, with kded under tdeinit;
- 15 rounds of konsole context menus, new tabs, selecting and copying
  text, and tab-bar tooltips;
- ten konsole windows that exit at once.

No log held a BadWindow. The zero means something. A minimal
TQApplication asking for a property on a nonexistent window prints, on
the same Xvfb, exactly the live log's lines (`X Error: BadWindow
(invalid Window parameter) 3`, `Major opcode: 20`) to its own stderr.
So such an error would have been seen. A first control,
`ksystraycmd --wid` with a bogus id, printed nothing, and is not one.

Two leads are ruled out. The errors follow working hours: 509 between
16:00 and 17:00 against 48 between 05:00 and 06:00, summed over the
log, so they come from use and not from the screensaver or lock path.
The live server has MIT-SCREEN-SAVER, so kdesktop's xautolock does not
use `xautolock_diy.c`, whose XQueryTree and XSelectInput walk over
every window would otherwise have matched opcodes 15 and 2. What
remains is a trigger this churn lacked, such as long-lived state,
another application, or a real window manager's timing, or a per-process
trace of the live session.

### 7. `tdelfeditor -e` strips GNU_RELRO from every TDE binary -- FIXED in libr

Found while packaging a TQt3 front end for netcfgd, where lintian reported
`hardening-no-relro` on a binary whose link line demonstrably carried
`-Wl,-z,relro`.

TDE's cmake macros run two commands on every binary and library after the
link, at four call sites in `TDEMacros.cmake` (the `COMMENT` lines are
1443, 1453, 1694 and 1705):

    tdelfeditor -m <target> ${ELF_EMBEDDING_METADATA}   # write SCM metadata
    tdelfeditor -e <target>                             # remove resource

Isolated on a copy of one linked binary, one command at a time:

    before      GNU_RELRO present
    after -m    GNU_RELRO present
    after -e    GNU_RELRO gone

So `-e` rewrites the ELF without carrying the segment across. Reproduced
from the other end as well: running the build's own link command by hand,
out of `CMakeFiles/<target>.dir/link.txt`, produces a binary with the
segment, and the build's own output of that same command does not.

It is not specific to anything built here. Stock binaries have none
either, while a non-TDE binary built on the same machine by the same
toolchain keeps its segment -- which is the control that makes this
TDE's tool rather than the compiler or the flags:

    /opt/trinity/bin/tdepowersave   none
    /opt/trinity/bin/tdesu          none
    /usr/bin/netcfgd-gui            GNU_RELRO

Every Trinity binary on a Debian system is therefore missing a hardening
measure the distribution applies by default, and **no packaging can put it
back**: the flag is honoured at link time and destroyed afterwards. Passing
it is still right, so that a fixed `tdelfeditor` takes effect for free.

**The fault is in libr, not in tdelfeditor or the cmake modules -- FIXED
and tested 2026-11-12.** Exported to
`patch/libr/fix-keep-relro-and-symbols{,-r141x}/`, two commits, not
submitted. tdelfeditor hands the rewrite to libr (`libr_open`,
`libr_close`), and libr does it with libbfd. Still present on stock 14.2:
`tdelfeditor -e` on a copy of `/usr/bin/ls` dropped the segment even
while reporting "resource section not found".

bfd copies the input's program headers only while every section inside
a segment keeps its flags (`copy_private_bfd_data`, bfd/elf.c:8268 in
2.44). Otherwise it rebuilds them, and the rebuild turns `PT_GNU_RELRO`
into `PT_NULL` (elf.c:7504). libr created every output section with
`flags | SEC_LINKER_CREATED`, so it always took the rebuild. objcopy
confirms the bfd half independently, over the same libbfd. A plain copy
keeps RELRO (1). Changing the flags of `.data`, which is in a segment,
drops it (0). Changing a section in no segment keeps it (1).

**A second libr bug came out of the same test.** `setup_sections()` set
each section's `output_offset` to its address. bfd adds the address
again when writing `.symtab`, so every static symbol in a rewritten file
was wrong: 25 of 25 moved in a test binary, 14 to exactly double. gdb
then answers `No symbol matches $pc`. `.dynsym` is untouched, which is
why linking never broke and why nobody noticed. Debug symbols and
backtraces are what it cost.

**How it was tested, without TDE's build.** libr is plain C. Its six
sources were compiled directly against `binutils-dev` 2.44-3, which was
fetched with `apt-get download` and unpacked into scratch, and linked
against the system libbfd. A one-shot driver clears or writes a resource
the way tdelfeditor does. Stock libr, built the same way, was the
control, and it reproduced the loss. The matrix was four targets
(stripped PIE `ls`, a `-z relro -z now` binary with symbols, `libz.so.1`,
and TDE's `konsole` with its `.metadata_*` resources) times clear and
write. With both fixes, every output matches its input in program
headers, sections, `.symtab` and `.dynsym`, apart from the written
resource. Resources read back, the programs run or load, and gdb
resolves `main`. The committed `libr-bfd.c` is byte-identical to the
tested file on both lines.

**A whole build through it (2026-12-17).** `package/libr1` builds the fixed
library, with the same 26 exported symbols as Trinity's. kmix compiled by
TDE's own cmake with that libr1 in place keeps `GNU_RELRO` in the program,
its library and the applet, and passes all 74 checks of `test/kmix-mixers`.
Our kmix package, linked with the same `-z relro` through the stock libr1,
has it in none. So a fixed libr1 on the machine that builds is enough;
installing it elsewhere changes nothing already built.

**What it does not reach:** armhf, where `.ARM.attributes` was once special-cased.
Passing the input flags unchanged is what that special case already did,
so armhf now gets the same treatment rather than a new one.

### 8. No display arrangement persistence or hotplug policy

Not a regression and not one of our patches -- a standing TDE gap, surfaced
2026-09-17 by the first reboot in eleven days. Recorded because it is what
the copyright holder actually wants fixed and because two hours went into
learning its shape.

Three symptoms, one absence:

- **The arrangement resets on every cold boot.** There is no `tderandrrc`
  and nothing in `.xsession` or Autostart runs `xrandr`, so at login the
  `modesetting` driver's default stands: both outputs enabled, side by
  side, the built-in panel primary at the origin. Whatever arrangement the
  previous session had was runtime-only state a reboot discards.
- **Kicker and the lock/login prompt then sit on the internal panel**
  (`XineramaScreen=0`, the output at the origin), so with the lid shut they
  are on a dark screen. `+lidfix3` removes the docked case of this by not
  locking at all; the panel-primary placement remains for anything else.
- **Nothing re-applies an arrangement on a RandR change.** A mirror set by
  hand did not survive a lid-close: with both outputs at one origin the
  driver collapsed them to a single CRTC and kept the *internal*, dropping
  the external, so the desktop rendered scaled onto the shut panel and its
  menus were unreachable. Observed once, with a `--scale-from` mirror;
  not proven for a plain same-resolution mirror, but any mirror shares the
  one-origin property the driver mishandled.

**Corrected 2026-11-18: TDE has the component, and it was never
configured.** This entry said R14.1 had no component owning display
policy across events, and that `tderandrtray` applied no chosen policy.
Both readings were of an unconfigured system. Since 2013 (and on
`r14.1.x`), the Displays control module (`kcontrol/displayconfig`)
saves named **profiles** -- each output's mode, position, primary flag,
on or off -- under `displayconfig/<name>` in the user's config, and
**hotplug rules** in `displayglobals`: "these outputs connected, those
not -> this profile". Three places apply them through
`KRandrSimpleAPI::applyHotplugRules()` in tdelibs:

- `tdeinit_displayconfig`, at login;
- `tderandrtray`, on every monitor device change (`deviceChanged()`);
- tdm, at its greeter.

All of it is gated on `EnableDisplayControl` in `displayglobals`, off
by default. The Dell had no `displayglobals`, so every symptom above is
what the default produces, not a missing component. So the "daemon on
each RandR change" this entry asked for already exists: a docked rule
and an undocked rule, each pointing at a saved profile.

Two things are still unknown, because they need a two-output machine.
The Dell is retired and `ml350g6-01` has one output.

- **Does `deviceChanged()` fire on a real dock and undock?** By the
  code, yes, but this has not been observed. tdehw makes each DRM
  connector (`card0-DP-1`) a Monitor device. On the udev `change` event
  the kernel sends for the card on hotplug, it re-reads each child
  connector's `status` and emits `hardwareUpdated`
  (`tdehardwaredevices.cpp`, `processHotPluggedHardware()`).
  `tderandrtray` connects that to `deviceChanged()`. Only `Updated` is
  connected, so a connector that is newly *added*, such as a DP-MST
  branch, is reached through its card's change event and not its own.
  This runs only while `tderandrtray` is running in the session.
  Triggering a change event needs root here.
- **Can a profile express mirror-crop?** That is both outputs at the
  origin, in different modes. **A profile file can, measured
  2026-11-18.** On the dummy server, a profile with `DUMMY0` primary at
  1024x768 and `DUMMY1` at 800x600, both at `AbsXPos=0`/`AbsYPos=0`, was
  applied through a hotplug rule by the installed
  `tdeinit_displayconfig`. It left a 1024x768 framebuffer with both
  outputs at `+0+0`, the smaller showing the top-left crop. That is the
  holder's policy exactly. **The module's UI cannot save it.**
  `applyMonitorLayoutRules()` in `displayconfig.cpp` makes every
  arrangement obey "do NOT overlap" and "touch on at least one side",
  and the module has no mirror or clone mode at all. Its two "Mirror
  screen" boxes are reflections. So TDE applied a mirror it could not
  offer. **That gap is closed** by `feat/displayconfig-mirror`; see
  *The Displays module can mirror* below. The rules themselves can be
  entered in the module. Its Hotplug Rules grid gives each output a
  three-state box: ticked is connected, cleared is disconnected, and
  the partial state is any (`createHotplugRulesGrid()`). So the whole
  policy can now be set without editing a file. That is: a mirror-crop
  profile, a laptop profile, a rule {external ticked} for one and a rule
  {external cleared} for the other. This is read from the code, not
  driven. Profiles also map
  `SCREEN n` to the n-th RandR output by position rather than by name,
  so a profile is only good for the machine it was saved on.

Three defects in the code behind them are now fixed. A rule with a
false condition could be applied (finding 12). A profile saved with
more outputs than the server has crashed whatever applied it
(finding 13). And with two outputs, the library called the wrong one
primary (finding 14).

The options recorded before the correction, kept because they are still
the alternatives: a policy daemon in tdepowersave (the holder's earlier
suggestion, now unnecessary unless the module proves unable to express
the policy), and `autorandr`, generic but per-machine and not TDE's own.

**The policy the holder wants, specified 2026-10-02.** The earlier text
left the policy open; it is now decided, and it is a **mirror, not an
extension**:

- **External connected:** the framebuffer is the external's native
  resolution, the external is primary and shows all of it, and the internal
  panel mirrors the **top-left crop** of it at the internal's own native
  mode. Both outputs share the origin; the larger framebuffer is what makes
  the internal a crop rather than a scaled copy. So it is a true mirror at
  the *external's* resolution, with the smaller laptop panel cropped -- not
  a common-resolution mirror (which would letterbox or soften the external)
  and not side-by-side extend.
- **External disconnected:** fall back to the laptop's native resolution.

The live recovery that realises the connected half, runtime-only and left
behind by nothing, is the shape an implementation reproduces:

    xrandr --output <ext> --mode <ext-native> --pos 0x0 --primary \
           --output <int> --mode <int-native> --pos 0x0

**Recorded as the holder's preference, not as "what other desktops do."**
The holder stated mirror is the common default; measured against the live
ones it is the other way -- GNOME, Plasma, macOS and Windows default a
docked laptop to extend and offer mirror as a toggle. That does not change
the decision, which is the holder's to make for TDE; it is noted so a future
implementer does not "correct" the policy to extend believing that is the
saner default. The policy to build is mirror-crop as above.

The policy is now a configuration for TDE's own profiles and hotplug
rules rather than code to write (see the correction above): a
`mirror-crop` profile for "external connected" and a laptop-only one for
"external disconnected". Trying it needs a laptop with an external
display, and that is the same wall this finding opens with.

**What was NOT done, deliberately:** no `autorandr` install, no
`/etc/trinity/tdm/Xsetup` edit, no persisted `xrandr` -- those fix one
machine, and the instruction was to fix TDE. The live `xrandr` used while
diagnosing is runtime-only and leaves nothing behind.

### 9. TDE reports this laptop as a desktop, hiding the lid settings

Found while making the docked policy configurable: the two new checkboxes,
and the pre-existing "Lock screen on lid close", were absent from the
configure dialog on this machine. Not a build problem -- they were
compiled in and rendered fine in a standalone preview of the dialog. The
`ConfigureDialog` subclass hides all three whenever `hwinfo->isLaptop()`
is false, and it is false here.

Measured, not inferred. `isLaptop()` is TDE's hardware layer reporting
`TDERootSystemDevice::formFactor()`, and a probe linked against `tdehw`
returns **`formFactor=1` (Desktop)** on a Dell Latitude 5430 whose DMI
chassis type is **10 (Notebook)**. The same probe finds **one `ACPILidSwitch`
device**, so the lid is plainly there; TDE just does not call the machine
a laptop.

That the checkbox was hidden all along is how the machine came to lock on
lid close with no visible setting for it: the daemon acts on lid events
regardless of the dialog, so the behaviour was reachable while its control
was not.

**Fixed in tdepowersave by asking the right question.** The dialog now
gates the lid options on whether a lid switch exists (`hasLid()`, recorded
from the ACPI lid device tdepowersave already connects to) rather than on
the form factor. `+lidfix5`. This restores the stock "Lock screen on lid
close" checkbox too, not only the new ones.

**The root cause is one layer down, in tdelibs -- FIXED, compiles, not
run (2026-11-12).** This entry used to say the layer "does not map that
chassis type". That was wrong: tdelibs never reads the chassis type at
all. `tdehardwaredevices.cpp` sets the root device to Laptop only if a
`Backlight` device is already listed when it is classified, and Desktop
otherwise. The Dell had `intel_backlight` and still came out Desktop, so
the guess failed even on its own terms. Whether that was enumeration
order was not established. The fix sidesteps the question:
`fix/formfactor-dmi-chassis{,-r141x}` reads
`/sys/class/dmi/id/chassis_type` (world-readable) and maps it to Desktop,
Laptop or Server, grouping the types as systemd-hostnamed does. The
backlight guess is kept only for firmware that says nothing. Exported to
`patch/tdelibs/`. Its only consumers are the hardware manager's dialog,
which already shows Server, and tdepowersave's `isLaptop()`. It compiles
against the 14.2 headers (see *Compiling against TDE 14.2 without
installing anything*), and a sabotaged copy fails at its two marked
lines. tdepowersave's `hasLid()` gate stays right either way.

**Run on master, 2026-11-13.** `libtdehw` was built from `origin/master`
twice: once with the fix, and once from the same tree with only
`tdehardwaredevices.cpp` reverted, as the control. The build used the
scratch root from *Compiling against TDE 14.2*, plus `libmagic-dev`,
`libeudev-dev`, `libxml2-dev`, `libxslt1-dev`, `libbz2-dev` and
`zlib1g-dev`. `LIBRARY_PATH` and `CPATH` point gcc at the root, because
`check_library_exists` ignores `CMAKE_LIBRARY_PATH`. The configure flags
were `-DWITH_ARTS=OFF -DWITH_ALSA=OFF -DWITH_SSL=OFF -DWITH_CUPS=OFF
-DWITH_PCRE2=OFF`, and the build needs both submodules. A probe prints
`rootSystemDevice()->formFactor()`. Other chassis types were bound over
`/sys/class/dmi/id/chassis_type` in an unprivileged mount namespace
(root to mount, then mapped back to the user, as in the sftp run):

    chassis            stock         patched
    7  Tower (real)    1 Desktop     1 Desktop
    10 Notebook        1 Desktop     2 Laptop
    23 Rack mount      1 Desktop     3 Server
    2  Unknown         1 Desktop     1 Desktop (backlight fallback)

So the Dell's case, a notebook with no backlight seen at enumeration,
now reads Laptop, and nothing that read Desktop correctly changes.

The process lesson is finding 4's, sharpened: the first "it is definitely
there" rested on a standalone render of the uic **base** dialog, which
does not run the subclass's `hide()`, so it could not see the very bug the
subclass introduced. The reboot that changed nothing was the tell that the
verified artifact was the wrong one. What settled it was measuring the
predicate -- `formFactor` and the lid-switch count -- on the real
hardware.

### 10. tdepowersave carries a netcfgd profile per power scheme

A feature rather than a fix, and the first cross-tool tie in this tree:
a power scheme can name a netcfgd profile to switch to when it activates,
so a battery scheme can trim the network. netcfgd owns what the profile
does; tdepowersave only names which profile goes with which scheme.

**Detection, not linking, which is the point.** Nothing here links
netcfgd. `TDEGlobal::dirs()->findExe("ncfg")` decides whether the feature
exists at all; `ncfg profile list` fills the combo and `ncfg profile set`
switches -- the same shell-out shape the panel-off code uses for xrandr.
The Networking page in the per-scheme toolbox is shown only when ncfg is
found and removed otherwise. The selection is stored by profile name, not
combo index, so it survives the list changing and an unknown name falls
back to not switching. Switching is silent (schemes flip on every
AC/battery change; a popup each time would be noise) and a failure is a
text line on the page, cleared on the next success. `ncfg profile set`
runs without a shell so a configured name cannot be interpreted.

**It is its own upstream pull request, not the lid's.** It shares the lid
branches locally, but it touches the scheme path and the netcfgd
relationship, not the lid, and the commit says to extract it before
submitting. It respects netcfgd's one-way rule: netcfgd needs no change,
its CLI already exposes profiles. Built into `+lidfix8`.

### 11. A tray toggle to temporarily inhibit power management

Asked for late: an easy way to tell tdepowersave to stop suspending,
dimming and locking for a while. It is a checkable tray item, "Do Not
Suspend or Lock the Screen", gating at the action points -- the inactivity
suspend and dim, and the lid-close branch -- rather than stopping timers,
so the paths that would act just return. Manual suspend/hibernate and the
power buttons still work (it inhibits the automatic responses, not the
machine), and a critical battery is left to act. Runtime only, so
"temporary" is until it is switched off or the session ends, which is the
semantics the word asks for. A passive popup confirms each toggle -- a
deliberate click, unlike the per-scheme switches that fire on every
AC/battery change and are silent. `+lidfix9`. Its own upstream PR, sharing
the lid branches only locally, like findings 10 and this one's siblings.

**The idle half, run on master (2026-11-13).** It used the sandbox
described under the autosuspend fix. The tray widget, which has no
system tray to sit in, is mapped on screen with `xdotool` and the item
checked from its menu, and a screenshot confirms the check mark. Under
a one-minute autosuspend, no countdown appears and the scratch
`/sys/power/state` is untouched after 90 s idle. The same build with
the toggle off suspends at the minute (the autosuspend run's control).

### 12. A display hotplug rule with a false condition can be applied -- FIXED

Found 2026-11-18 while correcting finding 8. `applyHotplugRules()`
(`tdelibs/tderandr/libtderandr.cpp`) scored each rule by how many of its
outputs were in the state the rule asks for, and applied the highest
score without requiring the rest to hold. So a single "docked" rule
{internal connected, external connected} is applied after unplugging,
because the internal output alone scores 1. And a "laptop" rule that
holds loses to a "docked" rule with more conditions, one of them false.
A complete laptop/docked pair, which is what the score was built for,
chose correctly; anything less complete did not.

**Fixed** on `fix/hotplug-rule-all-conditions` (master, `b1f08483f`) and
its `-r141x` twin. A rule now applies only when every output it names is
in its state; among those, the most specific wins as before, and an
absent output counts as disconnected. Exported to
`patch/tdelibs/fix-hotplug-rule-all-conditions{,-r141x}/`, PR 14.

**Run on this machine, against the installed 14.2 library, as
`test/hotplug-rules/`.** The installed `tdeinit_displayconfig` ran on a
private Xorg with the dummy video driver. That driver's 16 outputs
report a real connection state: `DUMMY0` starts connected, and enabling
another marks it connected, though nothing marks it disconnected again.
The patched function is preloaded over the installed library, so the
same binary is control and subject. Stock fails exactly the two cases
above and passes the other five. Patched passes all seven, including a
complete pair both unplugged and plugged in. An eighth case was added
for finding 13. The table is in the test's
README. The `r14.1.x` twin is a clean cherry-pick. On 2026-11-18 it
was syntax-compiled against 14.1.7's `tdelibs14-trinity-dev`,
`libtqtinterface-dev` and TQt headers, with no errors. An error planted
in the changed function was reported, so the compile reached it. It has
not been run. The same holds for the twins of findings 13 and 14.

TDE names outputs `:0:<name>` whatever the display (a FIXME in
`readCurrentDisplayConfiguration()`). A rule naming `DUMMY0` bare
matched nothing, and the first run's positive control caught that.

**An incident in the first run, recorded so it is not repeated.** Xorg
started as the user from inside the live session opened the seat
through libseat's logind backend. That **took control of session `c1`**
for a few seconds, and it then tried to take `/dev/dri/card0` (busy, so
refused). elogind restores a VT's mode when its controller lets go, so
the live VT7 may have been reset to text mode when that Xorg exited. The
session still reported active and its Xorg kept running. Nothing on the
desktop was looked at, since `:0` is not touched from here. The harness
now runs Xorg with no system bus, an empty `/dev/dri`, libseat's `noop`
backend and a private `/tmp`. **Never start Xorg from this session
without those.** Xvfb and Xephyr never open a seat, which is why every
earlier nested run was safe.

**And earlier runs left files in the live user's runtime directories.**
The 2026-11-13 nested sessions set `TDEHOME` but not `HOME` or `/tmp`.
They left `tdeinit-:9` sockets and eight dead launcher slave sockets in
`/tmp/tdesocket-funk`, and `~/.DCOPserver_ml350g6-01_:9` in `$HOME`.
None of them had a listener (`ss -xlp`), and all were removed by name on
2026-11-18. `test/hotplug-rules` avoids this with its private `/tmp` and
`HOME`, and `test/xds-drop` now does the same (`e1c40f9`).

### 13. A display profile with more screens than outputs crashes -- FIXED

Found 2026-11-18 by turning finding 12's lens on the rest of
`libtderandr`. A profile maps its n-th `SCREEN` to the n-th RandR output
by position. `applyDisplayConfiguration()`, `applyDisplayGamma()` and
the DPMS loop walked the profile's screens and indexed the server's
output array with no bound. So a profile saved with outputs the server
no longer has read past the array. That happens with a dock's extra
DP-MST outputs, another driver or another machine. The crash takes
down whatever applied the profile: `tdeinit_displayconfig` at login,
`tderandrtray` on a monitor change, or tdm's greeter. Before the
finding 12 fix, the matcher could pick a "docked" profile after
undocking, which is exactly the case with fewer outputs.

**Fixed** on `fix/display-profile-output-bounds` (master, `5afe17a94`)
and its `-r141x` twin, with identical hunks. Each loop stops at the
smaller count. Exported to
`patch/tdelibs/fix-display-profile-output-bounds{,-r141x}/`, PR 15.

**Run** as a case of `test/hotplug-rules/`. Its shim is now the whole
`libtderandr.cpp`, so it tests whichever branch the clone has out. On
the 16-output dummy server, stock crashes with SIGSEGV on a 20-screen
profile. gdb places it in `applyDisplayConfiguration()`, called from
`applyHotplugRules()`. Patched applies screen 0 and exits 0. The same
file built unpatched still crashes, and a 16-screen profile applies the
same before and after. With both branches combined, all eight cases
pass. The table is in the test's README.

### 14. libtderandr calls the wrong output primary -- FIXED

Found 2026-11-18, reading why every run printed
`ASSERT: "primary_set"`. `readCurrentDisplayConfiguration()` compared
each output with `XRRGetOutputPrimary()` and set `is_primary` to
**false** on a match and true otherwise. The comparison has been
inverted since 2011 (`7d5dd09ee2`). With one output, the fallback after
the assertion marks that output primary anyway, so a single-monitor
system never shows it.

With two outputs:

- the Displays module ticks "primary" on the wrong monitor, and pins
  the wrong one against dragging;
- saving that arrangement records the wrong output as primary, and
  applying the profile then makes it the real primary.

Nothing downstream compensates. `displayconfig.cpp` uses `is_primary`
as given.

**Fixed** on `fix/randr-primary-output` (master, `8fd2629ef`) and its
`-r141x` twin, with identical hunks. Exported to
`patch/tdelibs/fix-randr-primary-output{,-r141x}/`, PR 16. Profiles
saved before the fix keep the primary they recorded.

**Run** with `test/hotplug-rules/primary_probe`, a small program that
prints what the library reports, on the dummy server with two outputs
active. Stock names the other output whichever one RandR has as
primary. Patched names the same one as `xrandr`. All three tdelibs
fixes together pass all ten cases of the test.

### 15. lisa keeps the streams it was started with -- FIXED

Found 2026-12-15 (~/claude), upgrading funklapthai and acemagic-s1 with
`emerge -uD @world`. lisa-trinity's postinst restarted lisa, and lisa
kept emerge's apt output pipe as its stdout and stderr. Every package
was installed, but emerge waited an hour for an EOF that would come
only when lisa exited, and ended only when lisa was restarted by hand.
`lanbrowsing/lisa/main.cpp` forks, calls `setsid()` and `chdir("/")`,
and never redirects stdin, stdout or stderr. `strictmain.cpp`
(reslisa) is the same. apt itself waits only for dpkg, so it never
showed this, but anything that reads the output of the script that
starts lisa does.

**Fixed** on `fix/lisa-detach-stdio` in a tdenetwork clone (master,
`f0baa13a`) and its `-r141x` twin (`5e724fa9`, cherry-picked, the same
hunks). Both point the three streams at `/dev/null` after the greeting,
as daemon(3) does. Exported to
`patch/tdenetwork/fix-lisa-detach-stdio{,-r141x}/` (PR 22), not
submitted. The emerge side was fixed in apt-emerge
(`ac6f247`).

**Run** with `test/lisa-detach`. It builds lisa and reslisa from the
clone and starts each with its stdout on a pipe. This happens in a
user, network and PID namespace, where root can open lisa's raw socket
and installs nothing. It passed on both branches, and stock master
fails (`still holds the pipe`). The packaged lisa is not rebuilt here.
lisa is disabled on the ml350, funklapthai and acemagic-s1 anyway: its
default `/etc/lisarc` probes only 127.0.0.1, and nobody here browses
`lan:/`.

Also seen, not fixed: `--port`/`-p` is in lisa's help and its long
options, but missing from the `getopt` string, so `-p` is "invalid
option".

### 16. kmix reads its cards and controls once -- FIXED

Reported 2026-12-16 (~/claude; the holder wants the mixers refreshed). An
ALSA softvol control made while kmix ran showed only after a restart.
kmix walked the controls when it opened a card and looked for cards when
it started, and never again.

**An unplugged card also crashed it.** `Mixer_ALSA` closed the card and
deleted its `MixDevice`s, while the sliders still pointed to them. Turning
the wheel over one is a heap-use-after-free in stock master, seen with
AddressSanitizer (`MDWSlider::increaseVolume`).

**Fixed** on `feat/kmix-refresh` in a tdemultimedia clone. `MixerMonitor`
compares the controls on every ALSA event, so a change shows at once, and
looks for new cards every 5 s. The GUI drops its sliders, the list is
updated, and the sliders are made again. What decided the shape:

- **Both ways, not one.** An event tells of a control; nothing tells kmix
  of a new card, so those need the timer.
- **kmix identifies a control by its position**, and ALSA sorts "Master"
  first, so a new one shifts the rest. A master the user chose, and what
  was hidden, split or given a shortcut, is matched by name across the
  change. With the *default* master (the holder's setting) it is chosen
  anew, as a restart does; otherwise the new Master would still need one.
- **Nothing is rebuilt under an open menu, the tray's slider or a modal
  dialog.** They hold the same objects. The next 5 s tick does it.
- **The default card was open twice.** The second, leaked `Mixer` was what
  answered to `Mixer0` on DCOP, the name in the handbook; the visible one
  was `Mixer-1`, the name in the 14.0.9 release notes. There is one now,
  with both names.

Upstream had begun on cards twice, neither on controls: `feat/kmix-dyn`
(their PR 52, open since 2023) rebuilds everything, only while the window
is hidden, and `feat/kmix/mixer-detection` (2020) says not to merge it.

The note blamed a 50 ms poll with a 10 ms timeout in the GUI thread. That
timer does not run for ALSA: `needsPolling()` is false and a socket
notifier calls the read, so it costs nothing while idle. Left alone.

### 17. kmix cannot mute a control without a switch -- FIXED

Reported 2026-12-16 (~/claude; the holder wants it done in kmix). The
ml350's Master is a softvol, `pvolume` only. kmix dropped the mute, while
the tray and DCOP said it was muted.

**Fixed** on `feat/kmix-soft-mute`, on top of `feat/kmix-refresh`: the
volume goes to its minimum and kmix keeps the level. Raising it from
outside ends the mute. The level is written to `kmixctrlrc`, group
`SoftMute<card name>`, by the control's name and before the volume is
taken away, so quitting or a crash does not lose it.

**A minimum that can be heard offers no mute**, anywhere. The limit is
-40 dB, not `SND_CTL_TLV_DB_GAIN_MUTE` as the note proposed: the ml350's
softvol reports -51 dB and `mute=0` at its minimum, though it is silent
there, so that test would have refused the one control this is for.

**Its light is amber, not green** (the holder's idea, 2026-12-17), and dark
when muted like the others, because other mixers show the volume at 0. The
slider stays at the level the mute returns to. The holder asked whether it
should go down as well. Against it: the level would be out of sight, and
one notch of the wheel would end the mute at about 5 per cent. For it: kmix
would agree with alsamixer. Settled the same day, by the holder: it stays.

**Both run** with `test/kmix-mixers` on master: the real kmix, applet and
kmixctrl on a nested display, with cards made of text files by an ALSA
control plugin. No real card can be opened there. All checks pass, also
under AddressSanitizer, and stock master fails 22 of the first 70. The `r14.1.x` twins
pass the same 74 checks, run with TDE 14.1.7's own libraries laid over
`/opt/trinity` by `in-root` (`ROOT=`). They are packaged and installed on acemagic-s1; see *Our own builds of
Trinity packages*.

### 18. kmix forgets the chosen master channel -- FIXED

*Select Master Channel* wrote `UseDefaultMaster` to the top of `kmixrc`.
Since tdemultimedia 2cc6752c kmix reads it from `[General]`, so it found
the default there at every start and dropped the choice. Seen in the real
dialog: Line chosen, PCM again after a restart.

**Fixed** on `fix/kmix-master-setting` (from master, independent of the two
above). The dialog uses `KMixSettings` as the rest does, and the channel is
stored at once rather than when kmix quits. `test/kmix-mixers` clicks
through the dialog and restarts kmix.

### 19. twin keeps tens of megabytes for each window's shadow -- FIXED

Found 2026-12-20 from the size of the running processes: twin held 288 MB of
heap on the ml350 after ten days. Reading the heap from `/proc/PID/mem`, which
stops nothing, showed 249 MB of it in 23 blocks, each the area of some window
plus its shadow, times eight.

twin draws a shadow 10 pixels wide, and caches its opacity as a `double` for
every pixel of the window as well, once for active and once for inactive.
That is 38 MB for a window of 3434x1370. It is no leak, but it grows
with the number of windows and the area of the screen.

**Fixed** on `fix/twin-shadow-cache-size` (PR 23): the exposed rectangles only
are cached, in the order both readers walk them. `test/twin-shadow` runs twin
with each library, six windows of 1200x700, the focus moved round twice, one
moved and resized: 80472 KB more than with no window before, 4308 KB after,
and the four screenshots are the same to the pixel. The first comparison
was worthless, because Xvfb had reset its background to black and a black
shadow does not show on it. The harness now refuses to pass without a shadow.

The pixmap behind each shadow still has the area of the whole window, on the
X server's side and only on the current desktop. Not touched.

### 20. tdekbdledsync never reads the events it asks for -- FIXED

The daemon that keeps the keyboard lights right, which runs as root for as
long as the X server does, held 158 MB on the ml350 after ten days. It asks
XKB for every change of state, then polls instead and reads none, so Xlib
queues each press of a modifier or mouse button for ever.

**Fixed** on `fix/tdekbdledsync-event-queue` (PR 24), by discarding them once
the state is read. `test/kbdledsync` runs it without root, with a faked
keyboard and console: over 60000 presses of Shift the heap goes from 9140 to
35408 KB before, and stays at 692 KB after.

### 21. kded writes a line to the log at every change of a directory -- FIXED

`[systemdirnotify] SystemDirNotify::init(mInited)` was in this boot's
`.xsession-errors` 67814 times. It is a `printf` from 2012,
put in to delay a suspected race (bug 760). It helped only because its braces
were missing, which made the module do nothing. They were added in 2013,
and since then the line has had no effect at all. **Removed** on
`fix/systemdirnotify-log-noise` (PR 26). Compiled, not run.

### 22. kdesktop keeps the memory a background took to draw -- FIXED

kdesktop held 65 MB on the ml350, and the last 57 of its heap were free. It
had drawn a background and tidied up after, but glibc raises its threshold
for returning memory once a large block is freed, and kept the rest for ten
days. **Fixed** on `fix/kdesktop-trim-after-render` (PR 27) with a
`malloc_trim()` after the renderer's own `cleanup()`. `test/kdesktop-memory`,
on a screen of 3440x1440: 37 MB kept after a change of background before, 8
MB after.

### 23. TQt loses 415 KB each time the last window closes -- FIXED

`tdeio_uiserver`, eight days old, held 42 blocks of 315 KB where other
programs hold one. Each is the compose table of an X input method. TQt
opens one for the first window that gets the focus, and when the last such
window closes it forgets it without `XCloseIM()`. The comment there says that
call read freed memory, and that "a less serious memory leak" was preferred.
Any program that shows a dialog now and then loses that much each time.

**Fixed** on `fix/xim-close-on-last-context` in tqt (PR 28), by closing it.
`test/xim-leak` opens and closes 60 dialogs: 2.6 to 27 MB before, 2.6 to 2.6
after. What the comment feared was looked for: valgrind ran over 60 dialogs
with the fix and found no invalid access. A composed character can be typed
in the last dialog as in the first. With an XIM server (uim-xim) twenty
dialogs work too. Killing that server while a program is opening dialogs
hangs the program, with and without the fix. That is not looked into.

Two runs of this spoiled each other at first: Xvfb also listens on an
abstract socket, which a mount and PID namespace does not separate, so each
harness needs a display number of its own.

The `r14.1.x` twins of 6 and 19 to 23 have identical changed lines. Those of
tdebase were each compiled against the 14.1.7 headers, where a renamed
identifier failed in all but 21. tqt's was not compiled.

## Our own builds of Trinity packages

**Installed on acemagic-s1 and funklapthai since 2026-12-17, all 13 of them**
(holder: every fix on every desktop). With emerge from the files, plans equal
to apt's, upgrades only, `dpkg --audit` silent. tdm was restarted on both
the same evening (holder), and the new one's login screen came up. Somebody
has logged in through it on acemagic-s1 since: that session has `Class=user`.
It was most likely locked at 00:18:34 on 2026-12-18 and unlocked at 00:18:42,
when kdesktop started a new waiting locker. The FIFOs are the user's own, and
the log has no warning about them. **The ml350 gets them just before its
next reboot** (holder); simulated, its plan is the same 13. Trinity's
packages of the same versions are beside ours in `~/tde-pkg/theirs` on both,
to go back with. libr1 is among them only to have every fix: it changes
nothing already built.

**lisa starts when its package is installed**, though both have it switched
off: Trinity's postinst runs `invoke-rc.d` whatever the runlevel says. It was
stopped by hand on both, and has to be on the ml350.

`package/<name>/` builds a Trinity package with our patches, for debrepo,
which was made to carry them. The version is Trinity's with `+vibes1`. The
recipe is `package/trinity.mk`. It needs no root: the headers and tools are
unpacked and laid over `/usr` and `/opt` in a mount namespace. It fails if a
file of Trinity's is missing from ours, because tdepowersave's first build
came out with 23 of 320 files and still succeeded.

**kmix-trinity 14.2.0~pre197-0debian13.0.0+10+vibes1** (2026-12-17) has
findings 16, 17 and 18. `make deb` takes Trinity's source package of the
version installed here, whose commit is the one the branches start from,
adds the patches and builds only kmix-trinity. That is enough: nothing asks
for kmix at an exact version. The file list is the same as Trinity's.

**Tested on acemagic-s1**, installed with emerge (plan equal to apt's, one
upgrade, `dpkg --audit` silent). The installed files pass all 74 checks of
`test/kmix-mixers/harness.sh` there. `real-card.sh` then ran it on the
kernel's own cards: `snd-dummy` loaded, given a softvol-like control, muted,
unplugged and plugged in again through sysfs. All 13 checks pass, and no
control of the other cards changed. Nobody was logged in, so it has not been
used in a whole desktop session yet, nor with a USB card pulled out by hand.

**tdepowersave-trinity 14.2.0~pre94-0debian13.0.0+6+vibes1** (2026-12-17) has
the whole lid series, 13 commits. `smoke.sh`
starts the packaged program on an Xvfb with the system bus hidden, checks
that it is the package's and not the installed one, and opens its settings.
It is for a laptop, which here is funklapthai, in daily use by `few`.
Nobody has closed its lid with the new version yet.

**tdelibs14-trinity 14.2.0~pre456-0debian13.0.0+41+vibes1** (2026-12-17) has
the five tdelibs fixes: form factor, hotplug rules, profile bounds, primary
output, and the launcher takeover. Its files,
owners and modes are those of Trinity's package, all 140 shared objects
export the same symbols, and the 45 tests Trinity's build runs pass.
`package/as-installed` lays an unpacked package over `/opt/trinity` in a
mount namespace, so the test harnesses start the package itself, with no
shim:

    harness                     Trinity's             ours
    test/hotplug-rules          5 of 10 right         10 of 10
    test/tdeinit-takeover       launcher taken over   launcher survives
      with no session yet       (2026-12-13) starts   starts

It asks for `libeudev1` where Trinity's asks for `libudev1`, because it is
built on Devuan. All three desktops have it; a Debian machine would not.

**tdebase +vibes2 and libtqt3-mt +vibes1** (2026-12-20) add findings 19 to 23.
tdebase now also builds twin-trinity and kicker-trinity. libtqt3-mt is TQt's
own source package, 14.2.0~pre350-0debian13.0.0+3, built whole because its
rules expect every package of it, and only libtqt3-mt and libtqt3-mt-data
kept. Before installing, every harness of these findings passed against the
unpacked packages (`package/as-installed`), and so did `smoke.sh`. They are on
**acemagic-s1** since 2026-12-20, installed with emerge: plan equal to apt's
(33 upgrades, among them twenty of Trinity's own pre1137 to pre1139 that
twin and kicker need), `dpkg --audit` silent, each package at its file's
version. Not yet on funklapthai, which was off. The session there runs the
old ones until the next login.

The build ran into its own one-hour limit at a load of 100 on the ml350,
twice, after compiling everything. `LIMIT` is now three hours, and `make
resume` goes on from the objects left.

**tdebase, 14.2.0~pre1139-0debian13.0.0+39+vibes1** (2026-12-17): kcontrol,
kdesktop, konqueror, libkonq4, tdebase-tdeio-plugins and tdm have our seven
fixes, and tdebase-trinity-bin and kfind come along because the others need
them at exactly their own version. All eight go together. The rest of tdebase may stay
at the version it is, pre1132 on the ml350. Run from the packages, Trinity's of the same
version beside ours:

    check                                        Trinity's   ours
    smoke.sh: the locker's FIFOs are the user's  none        both
    smoke.sh: a file copied over sftp is dated   1970        2020, as it was
    smoke.sh: a folder opens in                  Cervisia    Konqueror
    smoke.sh: tdm sets the session class         no          yes
    test/xds-drop: the dropped file is saved     no          yes
    mirror-ui.sh: a mirror survives Apply        no          yes
    mirror-ui.sh: tick and untick                no box      as designed

**The folder fix was missing from the first build, and would be upstream.**
It adds a file, and Trinity's packages list theirs one by one, so cmake
installed it and konqueror-trinity left it out without a word. `NEW_FILES`
in the recipe names it and checks that it arrives. PR 6's text says that
`konqueror-trinity.install` in TDE's packaging repository needs the line.

**lisa-trinity 14.2.0~pre268-0debian13.0.0+13+vibes1** lets go of the pipe it
is started on, where Trinity's holds it, and its upgrade took emerge 5 and 9
seconds on the two machines where it once hung for an hour (finding 15).

**libr1 14.2.0~pre14-0debian13.0.0+11+vibes1** is for the machine that
builds; see finding 7.

## tdelauncher lost its socket -- FIXED

**Cause, found when it recurred on 2026-12-10** (reported by the
claude-guidelines session, inbox note 20261210T1243Z): a TDE program run
in the session without `XDG_RUNTIME_DIR` takes the launcher down.

1. libICE keeps the session's cookies in `$XDG_RUNTIME_DIR/ICEauthority`.
   Without the variable it reads `~/.ICEauthority`, here a file from 2022.
2. dcopserver rejects the connection ("ICE Connection rejected!").
3. `TDEApplication::dcopFailure()` takes any failed attach to mean that
   nothing is running, and `startKdeinit()` runs `tdeinit --suicide
   --new-startup`.
4. That tdeinit's `init_tdeinit_socket()` connects to the live tdeinit,
   sends it `LAUNCHER_TERMINATE_TDEINIT` (which ends its tdelauncher
   too), unlinks both sockets and binds its own.
5. Its tdelauncher inherits the same environment and is rejected too, so
   the new tdeinit exits with "Communication error with launcher".
   Both sockets stay behind, refusing connections; kded and dcopserver
   survive.

The live trigger was `~/claude`'s `backup/backup-warn`, which runs
kdialog through `sudo -u funk env DISPLAY= HOME= PATH=`: the rejection
came three seconds into its first test and both dead sockets carry the
next second's stamp. The 2026-09-15 event below has the same signature;
the same cause fits it but is not shown.

**The fix is in `startKdeinit()`**, `patch/tdelibs/fix-dcop-rejected-keeps-tdeinit{,-r141x}`
(PR 18): before starting anything it connects to the DCOP server
address the process would attach to, and starts nothing if a server is
listening there. A started tdeinit can never help while one is: its
dcopserver finds the running one and exits, so the only effect is the
takeover, whatever the reason the attach failed. A missing server, or a
dead socket left by one, still starts tdeinit as before. This covers
every caller -- `dcopFailure()`, `TDEUniqueApplication`, kfmclient, and
`TDESycoca` when the database is missing -- and leaves `tdesu`'s own
`tdeinit --suicide` alone, which runs as the target user.

**Rejected:** making `tdeinit --suicide` refuse to terminate a tdeinit
that answers. It is narrower in one way and wrong in another: a session
whose dcopserver had died but whose tdeinit lived would lose the restart
it gets today. The fault is the decision that nothing is running, which
belongs to `startKdeinit()`. Upstream's `fix/dcop-iceauthority-safety`
(`903fb1ae1`, open) protects ICE authority files from cross-user writes
and does not touch this path.

**Tested by `test/tdeinit-takeover/`**, in its own namespaces on `:9`,
against TDE 14.2 pre456, which is exactly tdelibs `origin/master`
`68c65cd4b`: the installed library and a shim of stock `startKdeinit()`
are both taken over; the shim from the fix keeps the session, and with
no session all three still start tdeinit. The `r14.1.x` twin has the
same added lines (compared mechanically) and was neither compiled nor
run. Not installed on `ml350g6-01`. The program that triggered it now
passes the desktop's `XDG_RUNTIME_DIR` (`~/claude` `e0337a6`).

### The event of 2026-09-15, as found

2026-09-15, eight days into a session. Every attempt to LAUNCH something
-- a menu entry, a file association, `tdecmshell` -- reported "TDELauncher
cannot be reached by DCOP", while programs that fork directly were
unaffected, which made it look intermittent.

Measured rather than inferred:

    connect /tmp/tdesocket-nabbe/tdeinit__0   ECONNREFUSED
    connect /tmp/tdesocket-nabbe/tdeinit-:0   ECONNREFUSED
    dcop | grep -c tdelauncher                0

So the message was literally true. The odd half is that `tdelauncher` pid
1808 was still in the process table, running since the session began on
2026-09-06: the process lived and its door was gone. Both socket files had
been bound at **17:44:54.893229420**, the same nanosecond, by a tdeinit
that had since exited -- leaving dead sockets at the path every launch
consults.

**What bound them was never established.** No user process started
anywhere near 17:44 (`ps -eo pid,lstart` shows only kernel workers), and
`.xsession-errors` holds nothing from that minute. Two headless
`tdecmshell` runs earlier the same afternoon are a candidate that cannot
be fully excluded -- the second used the real `TDEHOME` where the first
used a throwaway one -- but they ran on a separate Xvfb display two hours
before, and the dead sockets are `:0`'s.

Repaired in place with `tdeinit --no-kded`, `--no-kded` because kded was
still registered and healthy and a second one would have been a new fault.
Both sockets answered afterwards and the launcher re-registered. It left
the two orphaned tdelaunchers from 09-06 and 09-07 in the table, inert.

**If it recurs, capture this before restarting anything** -- the socket's
mtime pins the event to whatever was happening at that moment, which is
the one thing missing here, the trail having been two hours cold:

    stat -c%y /tmp/tdesocket-nabbe/tdeinit__0
    dcop | grep -c tdelauncher

## Open: the USB-C display hang -- NOT fixed, hardware retired

**The Dell this was reported on was retired by 2026-10-02**, and the
current machine has neither USB-C display output nor a lid. Nothing below
can be pursued until the hang is seen on hardware that is here. The
entry is kept as the record of what was measured and ruled out.

Reported by the copyright holder: an occasional hang when a USB-C display
is connected or disconnected **while the lid is closed**; a visible screen
appears to mitigate it. **Still not reproduced, and no mechanism is
established.** What follows is a lead and an instrument, not a repair.

### The forensic source is unreadable, and this was measured late

The kernel log cannot be read by this user. `dmesg` answers
`Operation not permitted`, and the account is in neither `adm` nor
`systemd-journal`, so `journalctl` shows only its own session's entries --
3542 of them this boot, all `pppd`, `dhcpcd`, `wpa_supplicant` and systemd
user units.

**Several searches were run against that log before this was noticed**, and
each reported no i915 faults, no GPU hangs and no DRM errors. Every one of
those results was vacuous: an empty result from a log that cannot contain
kernel messages says nothing whatever. The check that would have caught it
costs one command and asks what the log actually holds before reading its
silence.

Granting access is a root action and is the copyright holder's:

    sudo usermod -aG adm,systemd-journal <user>      # takes effect on next login

Until then, a hang leaves no trail that can be read here.

### A lead, in the right code path, and deliberately not acted on

`kdesktop_lock` has an unbounded self-rescheduling loop in exactly the path
a display hotplug takes. `LockProcess::doDesktopResizeFinish()`
(`kdesktop/lock/lockprocess.cpp:1075`) is driven by the resize timer whose
own comment reads *"should allow display switching operations to finish"*.
It does:

    while (mDialogControlLock == true) { usleep(100000); }
    mDialogControlLock = true;
    if (closeCurrentWindow()) {
            TQTimer::singleShot( 0, this, TQ_SLOT(doDesktopResizeFinish()) );
            mDialogControlLock = false;
            return;
    }

`closeCurrentWindow()` returns true for as long as `mDialogs` is non-empty,
and a dialog leaves that list only after its `exec()` returns. So a dialog
that does not close re-schedules this at **0 ms, with no iteration cap and
no timeout**: a permanent busy loop while the screen is mid-resize.

That is a real defect whether or not it is this hang. It is **not** being
patched, and the reason is the rule rather than caution: an explanation
this comfortable, arriving in exactly the right subsystem, is what stops
anybody looking further. Non-reproduction is what "intermittent" means, so
a speculative fix followed by a quiet week would prove nothing and would
retire the investigation.

There are also nine unbounded `while (mDialogControlLock == true)` spins in
that file, none with a timeout. Four are in the FIFO command handler, which
has no consumer on this system and therefore never runs.

### The fault predates TDE, which refutes the lead above

Reported by the copyright holder 2026-09-06: the hang was seen under KDE
Plasma **before the switch to TDE**, and was **much more frequent then**.
TDE became the display manager on 2026-07-28. So the fault existed on a
system that was not running any TDE code, and the resize loop recorded
below is **refuted as its cause** rather than merely demoted -- it can only
exist in kdesktop_lock, which Plasma never runs. It stays written down as a
real defect in its own right and is not this.

That moves the search below both desktops: the i915 driver, the
DisplayPort alt-mode path, the USB-C controller, or firmware.

### The frequency drop has two candidate causes, minutes apart

The hang became much less frequent after 2026-07-28. Two things happened
that morning:

    07:56:09   linux-image-6.12.96 installed, replacing 6.12.90
    08:00:51   display-manager.service -> tdm.service

**Four minutes apart, and either could account for it.** The desktop change
is the visible one and the kernel upgrade is at least as likely, so
attributing the improvement to the switch away from Plasma would be exactly
the comfortable explanation this file keeps warning about. Nothing measured
so far separates them.

Kernel history on this machine, from `dpkg.log`: 6.12.63 and 6.12.74
(2026-04-10, install), 6.12.90 (2026-06-15), 6.12.96 (2026-07-28).

### Two updates are available and neither has been applied

    BIOS      1.36.0, dated 2025-12-23   ->  1.40.0 offered via LVFS
    kernel    6.12.96                    ->  6.12.107 in the archive

`fwupdmgr get-history` reports **no history at all**, so firmware has never
been updated on this machine. USB-C DisplayPort alt-mode faults are
commonly firmware, and this is four BIOS releases behind.

Both are the copyright holder's to apply. **If the aim is to identify the
cause rather than only to stop the symptom, apply them one at a time with
enough time between to judge**, because doing both at once repeats the
2026-07-28 confound and will leave the same question unanswered.

### Xorg's logs are readable and hold nothing useful

`/var/log/Xorg.0.log` and `.old` are world-readable, which made them worth
trying. They record the initial modeset and then nothing about runtime
output changes -- the modesetting driver is silent about RandR
reconfiguration. Their only errors are input-device noise: touchpad jump
discards and "event processing lagging behind by 1036ms, your system is
too slow", which is a stall indicator worth remembering but is not a
display event.

So the kernel log remains the only source that would show a hotplug fault,
and it cannot be read here.

### An instrument hazard on this machine, found the hard way

**`grep` here is `ugrep`, and it silently skips files it decides are
binary.** `/var/log/Xorg.0.log.old` is "Non-ISO extended-ASCII text", so
every search over it returned nothing -- including a search for a string
visible in its own header. No error, no message, exit 1.

It was caught only because a file that documents `(EE)` and `(WW)` in its
own header reported zero of both. The counts previously taken from
`~/.xsession-errors` were re-measured with `-a` and are unaffected, that
file being plain ASCII: 83 lock-socket warnings, and BadWindow now 578
where it was 566, the session having run on since.

Pass `-a` when grepping any log on this machine, and treat an empty result
over a file whose encoding is unknown as unmeasured rather than clean.

### What would confirm or refute it

A spin loop and a blocked wait look identical from outside and differ in
one number: **CPU**. A spin burns a core; a block sits at zero.
`tool/hotplug-log.sh` samples `kdesktop_lock`'s CPU alongside lid state,
DRM connector status, DPMS state and RandR outputs, recording on change
with a periodic heartbeat, and flushing each line as it is written -- so
the entry immediately before the gap is what a hang leaves behind.

    tool/hotplug-log.sh [logfile]

It needs no root, changes nothing, and stops itself on any of three
conditions: an 8 MB size cap, a 24 hour time cap, or a signal.

If the next occurrence shows `kdesktop_lock` at high CPU, the loop above is
the answer and the fix is a bounded retry. If it shows zero, the fault is a
block and that loop is a red herring -- which is the outcome the entry
above is written to allow.

## Upstream packaging: libtqt3-apps-dev takes a file without Replaces

Not this project's to fix: it has no packaging, and the fault is in TDE's
own Debian packaging of TQt3. Recorded so that it reaches upstream with
the rest.

Upgrading a Devuan 3 machine from TDE `4:14.1.0~s149` (trinity-sb
buster) to 14.1.8 (chimaera) stopped the whole full-upgrade (`~/claude`'s
VM trial, inbox note 20261211T1615Z):

    trying to overwrite '/usr/lib/x86_64-linux-gnu/libtqassistantclient.so.1.0.0',
    which is also in package tqt3-apps-dev 4:14.1.0~s149-0debian10.0.0+12

The library moved from `tqt3-apps-dev` to `libtqt3-apps-dev`, which
declares only `Conflicts: tqt3-apps-dev (<< 4:14.1.0~)`. `14.1.0~s149`
sorts above `14.1.0~`, so the conflict does not apply, and there is no
`Replaces`, so dpkg refuses the unpack. Measured here 2026-12-13 from
apt's records, nothing installed: 14.1.7, 14.1.8~pre5 and 14.2.0~pre347
all carry that one relation and no `Replaces` or `Breaks`. The 14.2
pair no longer overlaps (`dpkg-deb -c`: the `.so.1.0.0` is only in
`libtqt3-apps-dev`, the `.so` link and header in `tqt3-apps-dev`), so
the fault is in the move, not in the current file lists. The fix is a
`Replaces:` with a matching `Breaks:` on `tqt3-apps-dev` in
`libtqt3-apps-dev`, bounded by the first version that no longer ships
the library; the note proposes `<< 4:14.1.8~`, and the exact bound needs
upstream's changelog, not read here. The workaround is `apt-get -f install` once
`tqt3-apps-dev` itself has been unpacked at the new version.

## Upstream work worth reusing before writing anything

**There is live upstream work on exactly this problem, and it is a
coordinated pair.** Both were opened 2026-08-23 against `master`, and both
report `mergeable=True`:

- **tdebase #779**, `feat/dbusscreensaver-refresh` -- "Add D-Bus ScreenSaver
  idle inhibition support". Updated 2026-09-01. Gives kdesktop an
  `org.freedesktop.ScreenSaver` interface.
- **tdepowersave #47**, `feat/idle-inhibition` (`b33256b`, +353) -- "Honor
  screen saver idle inhibition". Suppresses automatic DPMS, autodimming and
  inactivity autosuspend while an inhibitor is active, and resynchronises
  across kdesktop restarts.

One side publishes the inhibition interface, the other honours it. That is
the reported flakiness, being fixed upstream now. **Do not reimplement
this**; evaluate the pair, test it here, and report back through the PRs.

Note what it is and is not: `org.freedesktop.ScreenSaver` is the
**app-facing inhibit and query** interface. It is complementary to logind's
session `Lock`, not a substitute, and it does not touch either confirmed
bug below.

Also open, and relevant:

- **tdebase #531**, `feat/dbusscreensaver` -- the 2024 original of #779.
  `mergeable=False`; superseded. Kept here only so it is not mistaken for
  current work.
- **tdebase #653**, `feat/separate-tsak` (WIP) -- tsak is the other tenant
  of `/tmp/tdesocket-global`, so it might touch finding 1's territory.
  **Evaluated 2026-11-13: it does not.** It is one commit, 31bdb77a,
  splitting the `WITH_TSAK` and `BUILD_TSAK` build flags, with 10 lines in
  7 files. No line of it names the socket directory, the FIFOs or
  `mknod`, and every tdebase series here applies on top of it with
  `git am`.
- **tdebase #16**, `feat/fix-suspend-code` (WIP) -- suspend/hibernate paths.
  **Evaluated 2026-11-13: no overlap.** It is two commits from November
  2018, on a base from February 2019, and they add the
  freeze/standby/hybrid entries to the kicker menus and the ksmserver
  shutdown dialog. None of those files is one our patches change. It is
  stale rather than live work.

None of these has been evaluated for correctness yet.

**Re-measured 2026-11-12.** #779 and #47 are both still open and
unmerged; they were last updated on 2026-09-29 and 2026-09-17. Five
newer tdebase PRs touch the same ground. Every tdebase patch here was
applied with `git am` on top of each, without conflict, and none of them
supersedes ours:

- **#829** -- *kdesktop_lock: make control pipe shutdown wakeable* (4
  commits). It changes how the control-pipe thread stops, and not where
  or how the FIFOs are created, so finding 1's fix is still needed and
  sits beside it.
- **#816** -- *Integrate TDE with systemd graphical sessions*. It touches
  `starttde`, `CMakeLists.txt` and a systemd user target, not tdm, and
  sets no session class. Finding 2 stays open under it.
- **#830** (wait for lock readiness before suspending), **#832** and
  **#833** -- small kdesktop_lock fixes, with no overlap in substance.

## What the stable branch already offers

- **tdepowersave**: `r14.1.6..origin/r14.1.x` has **zero** non-translation
  commits. Nothing waiting.
- **tdebase**: real fixes since r14.1.6 -- konsole colon-separated CSI
  sub-parameters, kicker wheel scrolling, kcontrol builds against
  fontconfig-2.18, twin sizing. A rebuild from `r14.1.x` is worth something
  on its own.

## Building: master could not be built on the Dell

Measured 2026-09-06 on the Dell, and it shaped the workflow there. The
current machine runs 14.2 preview, which is `master`, so the inversion
below no longer holds. See *The machines these measurements come from*.

**Both repositories' `master` targets unreleased R14.2 tdelibs.** They
include headers that tdelibs 14.1.6 does not ship, so a build against the
installed desktop fails at the first compile:

    tdepowersave master   src/inactivity.h:24      tdeprocess.h
    tdebase master        kdesktop/lockeng.h:11    tdeprocess.h
                          kcontrol/.../bgrender.cpp    tdestandarddirs.h
                          kcontrol/.../bgsettings.cpp  tdesimpleconfig.h

    $ ls /opt/trinity/include/ | grep -E '^(k|tde)process\.h'
    kprocess.h
    $ dpkg -S /opt/trinity/include/tdeprocess.h
    (no package -- the header does not exist at 14.1.6)

The `k` to `tde` header rename is part of the divergence recorded above.
So the workflow has a wrinkle worth stating plainly: **develop on `master`,
where it cannot be compiled here, and test the `r14.1.x` backport.** That
inverts the usual arrangement, where you develop where you can run the
result. A patch is therefore never proven by the branch it is submitted on;
what is proven is the backport, and the two must be kept honest by
diffstat.

### The recipe that works

    cmake -S tdepowersave -B build/<name> \
          -DCMAKE_INSTALL_PREFIX=<stage> -DCMAKE_BUILD_TYPE=RelWithDebInfo
    make -C build/<name> -j12

    cmake -S tdebase -B build/<name> -DBUILD_KDESKTOP=ON -DBUILD_LIBKONQ=ON \
          -DCMAKE_INSTALL_PREFIX=<stage> -DCMAKE_BUILD_TYPE=RelWithDebInfo

`BUILD_ALL` defaults off in tdebase, so components are named individually.
`BUILD_LIBKONQ=ON` is not optional: kdesktop includes
`/opt/trinity/share/cmake/libkonq.cmake`, only `tdelibs.cmake` is installed
there, and no `libkonq4-trinity-dev` package exists on this machine -- so
libkonq must be built from source beside it.

**Nothing is ever installed.** `CMAKE_INSTALL_PREFIX` points at `stage/`
precisely so that a stray `make install` cannot overwrite the running
desktop under `/opt/trinity`.

## Build results for #779 and #47

Both backport cleanly onto `r14.1.x` and both compile with **zero
warnings**. The backports are faithful: the diffstat against the stable
branch matches the diffstat of the original PR against its own base, which
is what says the transplant changed nothing.

    #47   1 commit  onto r14.1.x   353 insertions, 30 deletions   matches
    #779  3 commits onto r14.1.x  1439 insertions, 37 deletions   matches

Verified in the artifacts rather than from make's exit status:

    screen::setDPMSInhibited(bool)            in screen.cpp.o
    SaverEngine::notifyIdleInhibitionChanged()  in libtdeinit_kdesktop.so
    SaverEngine::setIdleInhibited(bool)         in libtdeinit_kdesktop.so
    ScreenSaverService::createInterface(...)    in libdbusscreensaverservice.a
    TDEDbusScreenSaver::configureService()      in libdbusscreensaverservice.a

Local branches: `pr47` and `pr779` are the PRs as submitted; `pr47-r141x`
and `pr779-r141x` are the buildable backports.

### What the pair actually does, and what it does not

Two transports, which the titles do not convey:

- Applications inhibit through **D-Bus**, `org.freedesktop.ScreenSaver`,
  which is #779's new interface in kdesktop.
- kdesktop then tells tdepowersave over **DCOP** -- #779 emits
  `idleInhibitionChanged(bool)` from `SaverEngine`, and #47 adds the
  matching slot.

So this is a modern *inhibition* path bolted onto the existing DCOP
plumbing. **It is not a move to modern locking, and it touches neither
confirmed bug above.**

### Review findings on #47

- **Sound logic.** `applyDPMSSettings()` returns early while inhibited, so
  scheme timeouts cannot overwrite the saved DPMS snapshot;
  `setSchemeSettings()` was rerouted through it; and
  `handleDCOPApplicationRemoved()` restores normal handling if kdesktop
  dies. The one `setDPMSTimeouts()` call that bypasses the guard is in
  `_quit()`, restoring defaults on exit, where unguarded is correct.
- **Indentation is wrong for the file it patches**, and this is worth
  reporting upstream:

        PR 47 added lines       5 tab-indented,  74 space-indented
        screen.cpp on master  448 tab-indented,  10 space-indented

  It also introduces `m_`-prefixed members into a file using bare names
  (`autoDimmDown`, `got_XScreensaver`). The prefix is arguably the author's
  to choose; the indentation is TDE's own convention in TDE's own file.

Neither has been run yet. Building is not behaving.

## Examination without a running X session

The copyright holder cannot restart X, so nothing below touches display
`:0`. Recorded 2026-09-06.

**Neither project ships any test suite.** No `add_test`, no
`enable_testing`, nothing under a test directory in either tree. So there
is nothing upstream to run against these PRs, and any test has to be built.

### The inhibit-leak guard in #779 fires -- tested, after a wrong prediction

An inhibit API's classic failure is a client that dies without calling
`UnInhibit`, leaving the screensaver suppressed for ever.
`ScreenSaverInterfaceImpl::handleDBusSignal()` guards it: on
`NameOwnerChanged` for a unique name that lost its owner, it calls
`removeInhibitorsForSender()`. The logic is right -- it filters for names
starting with `:`, a non-empty old owner and an empty new one.

The question was whether the signal ever arrives. `dbus-1-tqt`'s own
documentation describes only client-side filtering and never mentions a bus
match rule; the library carries the string `destination='`, and
`NameOwnerChanged` is a broadcast with no destination. **That reasoning
predicted the guard could not fire, and it was wrong.**

`test/dbus-signal-delivery/` builds a `TQT_DBusProxy` exactly as
`ScreenSaverDBusWatcher` does and counts what arrives, against a
`dbus-monitor` control over the same window:

    probe          8 NameOwnerChanged received
    dbus-monitor  10 over the same window

Four client connect/disconnect pairs are eight events and the probe caught
all eight; the control's extra two are its own connection and the probe's.
The library registers a broad enough match. `make -C test/dbus-signal-delivery test`
re-runs it, needs no X, and stops itself after six seconds.

The lesson is the one this file keeps relearning: a plausible mechanism read
out of strings and documentation is not a measurement, and the control is
what makes "received 0" mean anything.

### Both object paths are exposed, which is not cosmetic

Commit `086f0e25e` publishes the interface on `/ScreenSaver` as well as
`/org/freedesktop/ScreenSaver`. That matters -- Firefox and Chromium have
historically called the legacy path -- so this is the difference between the
feature working for real browsers and only in principle.

The declared interface is `GetActive`, `Lock`, `SetActive`, `Inhibit`,
`UnInhibit` and the `ActiveChanged` signal. `GetActiveTime` and
`SimulateUserActivity`, which some implementations carry, are absent. Not
yet established whether anything here needs them.

### Cookie handling reads correct

`Inhibit` never issues cookie zero and skips a value already live if the
counter wraps. `UnInhibit` clears the SaverEngine inhibition *before*
dropping the last cookie and keeps the cookie if the DCOP call fails, so
internal state cannot drift from the engine's. Not exercised yet.

### The pair works end to end -- measured on a nested display

`test/inhibit-chain/` runs the patched `kdesktop` and `tdepowersave` from
`stage/` on display `:9` under a private D-Bus session and a private
`TDEHOME`. Nothing touches `:0`, the live DCOP, or `~/.trinity`. Measured
2026-09-06:

    kdesktop registered on DCOP; org.freedesktop.ScreenSaver claimed
    tdepowersave registered on DCOP
    Inhibit("harness", "end-to-end probe")  ->  uint32 1

    KDE: Inhibit: cookie(1), application(harness), reason(end-to-end probe)
    TPS: WARNING: Could not inhibit DPMS
    KDE: Removing inhibitor cookie(1) for disconnected D-Bus client(:1.2)

Those three lines are the whole chain: kdesktop accepted the D-Bus call,
tdepowersave's slot ran, and the cookie was released when the client
vanished.

**The tdepowersave warning is the evidence, not a fault.**
`screen::setDPMSInhibited()` returns false when the server has no DPMS
extension, so that line appears only if the D-Bus to DCOP to slot chain
reached it. Its absence would mean a break. This is the probe-placement rule
paying off: the observable was chosen because it can only be produced by the
thing under test.

**The third line is the leak guard firing in the real program.**
`test/dbus-signal-delivery/` established in isolation that the signal
arrives; here the production code path released a dead client's cookie
unprompted. Two independent observations, one synthetic and one real.

### The ceiling: no nested server has DPMS

Neither Xvfb nor Xephyr provides the DPMS extension, with or without
`+extension DPMS` -- both answer "Server does not have the DPMS Extension".
So **the final X call, actually zeroing and restoring the DPMS timeouts,
cannot be observed on any nested display.** Everything up to that call is
confirmed; the call itself is not, and confirming it needs the real display
and therefore a session that can be restarted.

### An orphan escaped the trap, and why

The first harness run left `dcopserver --nosid` reparented to init. It
daemonises unless given `--nofork`, so the recorded `$!` was a parent that
exited while the real daemon outlived the EXIT trap. It was killed by hand
after being distinguished from the live session's two `dcopserver [tdeinit]`
processes by start time -- 32 seconds against three days.

Fixed by passing `--nofork` and by having the trap also sweep processes
matching the private `TDEHOME`, a path no other session on this machine can
produce. Recorded because a PID list reads like complete cleanup and is not
one whenever a child forks.

## Confirmed in production, 2026-09-06

All three are installed on this machine and verified on a real session,
which is a stronger claim than the staging tests that preceded them.

    session c1   before:  Class=greeter  CanLock=no
                 after:   Class=user     CanLock=yes

    /tmp/tdesocket-nabbe/kdesktoplockcontrol-0       prw------- created on lock
    /tmp/tdesocket-nabbe/kdesktoplockcontrol_out-0   prw-------

    "unable to create control socket": 83 per session before, 0 after

`tool/verify-fixes.sh` reports `pass=4 fail=0 unknown=0`. It reported
three failures against the same machine before the install, which is what
makes the pass worth reading.

Two ordering facts the verification depended on, worth keeping because both
would have produced a false negative:

- **The tdm fix cannot show in a session older than the install.** The class
  is fixed at session creation and `CanLock` is const, so the first run
  after installing still reported `Class=greeter`. It needed a reboot.
- **The lock helper is resident.** kdesktop pre-spawns
  `kdesktop_lock --internal` once and signals it to lock, so after an
  install the running helper is still the old binary --
  `/proc/<pid>/exe` pointed at a **deleted** inode. Locking before the
  reboot would have exercised the code being replaced.

**The docked-lid behaviour is still unconfirmed on real hardware.** It needs
an external display and a lid to close; `test/docked-detect/` reaches the
RandR query and the name matching and no further.

## Defects found in my own patches, and fixed

Reviewed 2026-09-06 after the fixes were already installed and working.
Four, in two of the three patches; the tdm one was clean.

**The FIFO patch kept a umask call it did not need.** The original set
`umask(0)` process-wide and never restored it; the first version of the fix
restored it, which is better and still wrong. `ControlPipeHandlerObject::run()`
is a worker thread, so for that window any file the rest of the process
created got whatever mode it asked for. It was never needed at all: a umask
can only clear bits, `0600` has none a sane one would clear, and the `chmod`
that follows sets the mode outright. Removed rather than repaired.

**It also chmod()ed a file it had failed to create.** Harmless, and sloppy
in a way that would confuse the next reader. Guarded.

**The docked patch put its `#include` at column 0** inside a tab-indented
`extern "C"` block -- the exact defect written up against upstream PR 47
two sections above, committed here in the same session. Reviewing one's own
patch by the standard applied to somebody else's is apparently not
automatic.

**And it called RandR with no error handler.** `externalDisplayConnected()`
runs *while the display is changing*, which is the one moment an output can
be removed between `XRRGetScreenResourcesCurrent` and `XRRGetOutputInfo`:
the resource list is a snapshot, and an id the server has since dropped is
an X error rather than a null return. It runs under the file's own
`badwindow_handler` now, as every other X call in that file does.

Both rebuilt with no warnings, and both tests re-run against the corrected
builds and still discriminate.

**A fifth was in the test rather than the patch.** `test/lock-fifo/`
counted every `kdesktoplockcontrol*` in the socket directory to prove the
display under test started clean -- including the live session's own `-0`
pair, which it must not remove. It reported "2 present" for a clean `:9`,
which is the opposite of what the guard is for. It counts `*-9` now.

## Submitting upstream

`pr-descriptions.md` holds the three pull request descriptions, ready to
paste. It is a separate file rather than a section here because it is an
outbound artifact meant to be copied verbatim into a web form, with a
different lifecycle from this record: once submitted it is history.

**Nothing has been submitted, and one thing blocks it.** There are no
credentials for `mirror.git.trinitydesktop.org` on this machine -- no
`.netrc`, no credential helper, and a push dry-run fails asking for a
username. The sign-offs TDE's DCO asks for were the other; the holder gave
them on 2026-12-17.

Verified 2026-09-06, after the self-review corrections: every backport
still matches its master branch, which is what says the transplant changed
nothing.

    fix/lock-fifo-per-user    2 files, 58 insertions, 13 deletions   both
    fix/tdm-session-class     1 file,  13 insertions,  1 deletion    both
    feat/lid-docked           7 files, 101 insertions, 1 deletion    both

## The locker's resize loop -- FIXED

**Fixed 2026-09-07** on `fix/lock-resize-retry` (master) and
`fix/lock-resize-retry-r141x` (stable, built clean). Not submitted
upstream, and **not runtime tested** -- the trigger is a dialog that
declines to close, which has not been reproduced here.

`doDesktopResizeFinish()` re-armed itself at **zero milliseconds** for as
long as `closeCurrentWindow()` kept reporting true, with no cap.
`closeCurrentWindow()` reports true for as long as anything remains in
`mDialogs`, and a dialog leaves that list only once its `exec()` has
returned. So a dialog that will not close is a busy loop at whatever rate
the event loop turns: the resize never finishes and the process sits on a
core.

Now retries at 50 ms up to 40 attempts -- two seconds -- and on running out
finishes the resize anyway rather than never, putting `mClosingWindows` and
`mForceReject` back to rest so the next resize starts clean. Finishing with
a stale dialog on screen is the better of the two outcomes available at
that point.

The wait on `mDialogControlLock` in that same function is bounded too.
Every site that sets the flag clears it before returning, so the ceiling
should not be reachable; it is bounded because an unbounded spin inside a
screen locker is a hang with no escape for whoever is sitting in front of
it. Eight further such spins remain elsewhere in the file, four of them in
the FIFO command handler. **Finding 1's fix makes that handler run for the
first time**, since the FIFOs could never be created before, so it was
reviewed on 2026-11-12 rather than left as dormant. Every site that sets
`mDialogControlLock` -- the resize finish, `doFunctionKeyBroadcast()`
and the handler's own cases -- clears it within one synchronous call,
and none runs an event loop while holding it. `closeCurrentWindow()`
only calls `close()` or `closeDialogForced()`, and the info and query
dialogs' `exec()` comes after the release. So on the main thread the
handler's spins can never find the flag set. Delivered on the pipe
thread instead, they wait at most for one of those short calls. Neither
can hang the locker, and they are left as they are. Upstream's #829,
reworking the pipe thread's shutdown, is in the same code.

**Why this was done before the output-switching work**, rather than after:
a desktop resize while the screen is locked is exactly what a laptop does
when its lid closes onto an external display. Disabling an output on lid
close would turn this path from rare into certain, and it is the wrong
order to make a known-fragile path routine and then fix it.

**The ordinary resize path, run on master (2026-11-13).** Xvfb cannot
resize; its RandR offers one size and refuses new modes. The test
therefore used Xephyr, unpacked from `xserver-xephyr` into scratch, run
as `:9 -resizeable` inside an Xvfb `:8` host, so `:0` was never
involved. Resizing Xephyr's host window resizes `:9` through RandR.
Each locker ran with `--forcelock` and had its unlock dialog open, and
the screen was then grown from 1280x900 to 1600x1000. Everything ran in
a PID namespace, so nothing outlived the run:

    installed 14.2 locker   resize completes, 0.14 s CPU in the next 10 s
    patched (master)        resize completes, 0.14 s CPU, dialog
                            re-centred on the new size, still locked

So the unlock dialog closes on resize as it should. The fix changes
nothing on the path that is taken. The bounded branch needs a dialog
that refuses to close, which this did not produce and which has still
not been reproduced.

## Switching off the internal panel on lid close -- IMPLEMENTED

**Written 2026-09-07** on `feat/lid-panel-off` (master) and
`feat/lid-panel-off-r141x` (stable, built clean). Branched from
`feat/lid-docked`, whose detection it reuses. Not submitted upstream, and
**the state-changing half is not tested** -- see below.

The three questions this design left open were answered by the copyright
holder delegating them, and decided as follows.

**RandR to read, `xrandr` to write.** Not either/or: reading mode, position
and primary flag through the API is exact, while parsing `xrandr --query`
is not; but writing through the API means reimplementing framebuffer-size
computation, whose failure mode is a corrupted screen rather than an error.
`runXrandr()` blocks deliberately, because the verification that follows is
meaningless against a process still running.

**Refuse when more than one internal panel is found.** A dual-panel laptop
has two and only one is behind the lid. Nothing visible here says which,
and refusing costs those users nothing they have today.

**A separate pull request from `feat/lid-docked`.** They share detection
and not risk: that one declines to act and fails safe, this one acts and
fails dangerous. A reviewer should be able to take the first without
judging the second.

### A defect found in it, before it was ever installed

`runXrandr()`'s return value was **ignored at all five call sites**. The
important one: if `xrandr` could not be run, `disableInternalPanel()`
carried on, found `enabledOutputCount()` still at 2 so the "did anything
survive" check passed, and set `m_panelDisabled = true` -- **recording the
panel as switched off when nothing had touched it.** The lid-open path
would then reconfigure a panel that had never been disabled.

All five are checked now, and each failure says how to recover by hand:

- the `--off` call returns without recording anything;
- the rollback and the restore log at error level with the exact
  `xrandr --output NAME --auto` needed, because those two are the paths
  that end with a display nobody can see;
- and success is no longer taken on trust: `internalPanelIsOff()` confirms
  the panel actually went dark, since xrandr exiting zero is not evidence
  that it did anything.

**A branch mix-up went with it.** The corrections were made while the
checkout sat on the r14.1.x branch, so for a while `master` carried the
uncorrected version and the stable branch the fixed one -- the reverse of
the workflow. Caught by the two diffstats disagreeing, 461 against 504,
which is exactly what that comparison is kept for. Master was rebuilt from
the corrected branch and both are 504 again.

### What the probe reaches, and what needs a real lid

`test/docked-detect/` exercises every read-only helper against the real
build. Measured on the docked machine and on a nested server with no panel:

                                  real (docked)   nested (no panel)
    internalPanelOutput()         true (eDP-1)    false
    enabledOutputCount()          2               1
    internalPanelIsOff()          false           false

The nested case is the one worth having: **both refusal conditions hold at
once**, so the fail-closed behaviour is observed rather than asserted.

All three state-changing entry points are exercised on a nested server,
where they are guaranteed to refuse, and the refusal is checked by
observing that the enabled-output count did not move:

    disableInternalPanel()   false, outputs 1 -> 1
    restoreInternalPanel()   false
    healInternalPanel()      false, outputs still 1

What that does **not** reach is the acting path: record, switch off,
verify, and the rollback when verification fails. Those want a real lid and
a real external display. So what is established is that the code compiles,
that the detection it gates on is right in both directions, and that every
guard refuses when it should -- not that switching off and back on works.

**Trace logging cannot help here and it is worth knowing why.** The build
defines `NDEBUG`, which compiles `kdDebug()` away, so `--dbg-trace`
produces nothing whatever and an empty log says nothing about whether a
code path ran. Two runs were spent on that before the cause was found.
Calling the functions directly from a probe is the route that works.

### The design, as built

### The problem it solves

Closing the lid turns off the backlight. It does not disable the RandR
output, shrink the desktop or renumber the Xinerama heads. So a docked
machine with the lid shut keeps a 1920x1080 region of its desktop that is
physically invisible, and anything placed there is lost. Kicker is only the
visible symptom, being pinned to head 0; **any** window can land in that
region, which is why fixing kicker alone would be papering over one case of
many.

Nothing else on the system does this. There is no display-switcher daemon
in TDE, so it belongs in the thing that already owns the lid event.

### The risk is smaller than it first appears, and this is why

The obvious fear is a black screen with no way back. Working through it,
the dangerous case mostly is not one:

- **External unplugged while the lid is shut, internal already off.** No
  display -- and a closed laptop with no external is a machine showing
  nothing anyway. The user is not looking at the panel. It resolves the
  moment the lid opens.
- **So the whole safety burden falls on one path: re-enable on lid open.**
  That is a single trigger tdepowersave already handles, and it must fire
  unconditionally, ignoring any stored state, every time.

What remains genuinely dangerous is narrower:

- **A convertible reporting lid-closed in tablet mode**, where the internal
  panel is the display in use. The "another enabled output exists" guard
  covers this in practice, since such a machine rarely has an external
  attached in that pose -- but the lid switch is lying and no code here can
  tell.
- **tdepowersave dying while the output is off.** Nothing would restore it.
  Answered by a startup self-heal below.

### Invariants

1. **Never disable the last enabled output.** Decided by counting enabled
   outputs, not by "an external is connected" -- that closes the unplug
   race, where a check on connectedness passes just as the external goes.
2. **Verify afterwards that a CRTC is still active, and roll back if not.**
3. **Re-enable on lid open unconditionally**, whatever state is recorded.
4. **On startup, if the lid is open and an internal output is disabled,
   enable it.** This is the crash and restart path, and it costs one check.
5. **Fail closed.** If no output is recognised as internal, do nothing.

### Identifying the internal panel

The kernel names DRM connectors `<type>-<index>` from a fixed table, so
`eDP`, `LVDS` and `DSI` are the type rather than a guess, and
`/sys/class/drm/card*-*/enabled` gives the enabled count invariant 1 needs.
RandR output names mirror the DRM names for modesetting, intel and amdgpu.

They do not for the proprietary NVIDIA driver, which spells things
`DFP-0`. There the match simply finds nothing and rule 5 applies: no
internal output identified, no action. That is the correct failure.

### Mechanism, and the open question in it

Shelling out to `xrandr` is the cheap route and matches what the lid path
already does for `xset`. It also recomputes the framebuffer size, which
doing this through the RandR API would mean reimplementing.

Against it: restoring must put back the exact previous mode, position and
primary flag, so the configuration has to be recorded before disabling
rather than restored with `--auto` and hoped over.

**Whether that is acceptable in a power manager is the holder's call.**
It is a second process spawned from a hardware event, and it is the kind
of thing upstream may object to.

### Ordering, which is not arbitrary

Disable the output **before** locking, not after. The locker then draws
once on the final geometry instead of resizing underneath itself.
`fix/lock-resize-retry` bounds that path now, but bounded is not the same
as unnecessary, and the cheaper arrangement is to not provoke it.

### Configuration

Opt-in, defaulting **off**. Not because the feature is wrong, but because
its worst outcome is an invisible screen on somebody else's laptop, and a
default that can do that will be judged by its worst day rather than its
average one. `ignoreLidCloseWhenDocked` was defaulted on for the opposite
reason: its worst outcome is a machine that stays awake.

### What it deliberately does not do

- **Notice the external disappearing while the lid is shut.** That needs
  RandR event handling, which tdepowersave has none of, and by the argument
  above it does not need to: lid-open restores.
- **Handle multiple internal panels.** Dual-screen laptops have two eDPs
  and only one is behind the lid. Not distinguishable here; rule 5 could be
  tightened to refuse when more than one internal output is found.
- **Run under XWayland.** Outputs there are virtual and disabling them is
  meaningless. Upstream has a live `feat/run-in-xwayland` branch, so this
  will need an answer eventually, not now.

### Open questions for the holder

- `xrandr` subprocess, or the RandR API with the framebuffer arithmetic
  that implies?
- Refuse when more than one internal output is found, or act on the first?
- Is this one PR with `feat/lid-docked`, or a separate one? They share the
  detection code but not the risk profile: one declines to act, this one
  acts.

## Splitting display-off from lock and suspend on lid close -- IMPLEMENTED

**Written 2026-09-22** on `feat/lid-panel-off-r141x`, built as `+lidfix10`.
The holder's framing, verbatim: display-off, lock and suspend are "3
disparate things", and on lid close the display should at least switch off
its light, and switch off driving the internal panel too where that saves
power and is not risky.

The tangle was real. Both the inhibit gate and the docked-ignore path
`return`ed early doing nothing, so under a shut lid the internal panel
stayed lit in exactly the two modes a user reaches for when stowing the
machine. Upstream's `forceDpmsOffOnLidClose` did blank the display, but
only in the undocked lock path, and via `xset dpms force off` -- which is
**global**, so it could never be used docked without blanking the external
too.

The restructure makes powering the internal panel off its own step, run
**first and unconditionally** on lid close (session active), before the
inhibit gate and independent of lock, suspend and the docked policy. A shut
lid is never being looked at, so this is the one lid-close response that is
always wanted. `powerSaveInternalDisplay()` picks the mechanism and records
what it did so the lid-open path undoes exactly that:

- **docked** (an external display is driving): `disableInternalPanel()` --
  the internal output goes off entirely, light and drive both, external
  untouched. Restored by the unconditional `restoreInternalPanel()`.
- **alone** (the internal panel is the only display): `forceDPMSOff()` --
  a power state, not a configuration change, so no zero-display moment, and
  it restores on the next input event. Global DPMS is safe here precisely
  because there is no external to blank. Lid-open resets the scheme to undo
  the forced xset state.
- **light-only** (`lidDisplayLightOnly=true`): dim the backlight to nothing
  and change no display configuration or power state at all. The saved
  level is restored on lid-open.

### The setting the holder asked for

`lidDisplayLightOnly`, a `[General]` config key, default false. Set, it
forces the gentle backlight-only mechanism in every case; unset, the fuller
kill (disable the output docked, DPMS off alone). Its reason is the holder's
own: "some setups don't seem to be able to handle changes or zero displays",
so the safe path is one that reconfigures nothing and only darkens the
backlight.

It is surfaced (`+lidfix12`) as a checkbox in the lid-close button
configuration, "On lid close, switch off only the backlight, not the
display", on the Button Events page directly under the docked lid-action
option, with a tooltip stating the compatibility purpose. It is a permanent
per-machine setting, not a situational one, so it lives with the permanent
lid configuration and applies to every lid close for whatever reason: checked
means a lid close only dims the backlight and never touches the display;
unchecked, the display itself is switched off, which is the default. It loads
and saves in the general group beside the lock-mode combo and the docked
action, and is hidden when `hwinfo->hasLid()` is false, exactly as those two
are. `forceDpmsOffOnLidClose`, the master, remains config-file-only.

**A false start recorded so the reasoning is not lost.** `+lidfix11` put
this in the tray menu as a runtime toggle, on a misreading of "add the menu
entry". The holder's correction was that this is a compatibility setting for
setups that break on display reconfiguration -- permanent, set once, and
therefore belonging in the lid-button configuration, not a menu toggle you
flip situationally. The tray commit was unpushed and was dropped rather than
carried, since the branch is meant to read as a clean change.

### Settings consolidated

`forceDpmsOffOnLidClose` becomes the single master enable for all of the
above, default on -- the name is now historical (it does more than DPMS) but
kept so existing configs and an existing `=false` opt-out still read, and
its code default is raised from false to true to match the shipped rc and
the holder's "by default" want. `switchOffPanelOnLidClose` (mine, never
released) is retired, folded into the master; the startup panel-heal now
gates on the master too. The two stray `forceDPMSOff()` calls inside the
docked-lock and undocked-lock branches are gone -- the panel is handled once,
at the top, which also removes the docked case where the global DPMS call
would have blanked the external.

### Verified on the real two-display setup

Built and installed as `+lidfix10`. **Verified end to end 2026-10-02 on the
real two-display setup** (external DP-1 3440x1440 + internal eDP-1), across
physical lid cycles, before this machine was retired:

- **Docked display-off (`disableInternalPanel()`).** Lid open, both outputs
  live; lid close -> `eDP-1`'s RandR output disabled (no active mode, not
  merely backlight-dark), `DP-1` stayed at 3440x1440, nothing locked
  (`isBlanked` false) or suspended. Open -> `eDP-1` active again.
- **The attribution was proven, not assumed.** At boot with the lid shut the
  kernel brings `eDP-1` up disabled, so a lid-close output-disable could in
  principle be the kernel rather than our code. The `lidDisplayLightOnly`
  run settles it: with that set, lid close left `eDP-1`'s output **active**
  and dropped the backlight to 0 -- so the kernel does not disable the output
  on a lid event, and the disable in the default run was ours.
- **Light-only restore.** Lid open after the light-only close -> backlight
  climbed from 0 back to full (96000), exercising `m_savedLidBrightnessLevel`.
- **Docked lock (`lockOnLidCloseWhenDocked`).** With it set and the action
  off, a fresh-daemon first lid close brought the lock screen up on the
  external while the internal stayed in display-off. So the dedicated docked
  lock fires, independently of `performLidActionWhenDocked`.

**Two symptoms reported mid-test did not survive a clean run, recorded so
they are not re-chased.** First, that the docked lock was gated by
"perform the lid-close action, even when docked"; second, that the first
lid close never locked. `handleLidEvent` couples neither -- the lock fires
on `lockOnLidCloseWhenDocked` alone -- and the fresh-daemon first close
above locked cleanly. Both reports came while several config keys and the
blank/lock state were changing between closes, and `isBlanked` was seen to
flip within seconds; they were test-churn, not code faults. The lazy
`SCREENSAVER_STATUS` init in `screen::lockScreen()` was the suspected
mechanism for a first-close miss and was tested for directly by restarting
the daemon; it did not reproduce.

The test keys (`lidDisplayLightOnly`, `lockOnLidCloseWhenDocked`) were
written for the runs and removed after; the machine was left at defaults.

## Portability: the lid handling without systemd

**Traced 2026-09-25 from the source**, prompted by the holder asking whether
the lid work carries to Devuan and other systemd-free desktops -- the
project's own premise, since this is the only systemd machine and it is
going away. Read as a set of dependencies rather than a yes/no, because the
pieces differ.

**No init system in it at all -- the mechanisms.** Panel-off is `xrandr`,
DPMS is `xset`, backlight is a `/sys/class/backlight` write through the TDE
hardware library. All X11 and kernel. And the lid event itself is read
directly from the kernel ACPI lid switch as a tdehwlib event device
(`TDEEventDeviceType::ACPILidSwitch`, `hardware.cpp` around 798), emitted as
`lidclosetStatus`. Nothing consults a login manager to know the lid closed.

**A session/seat service is needed -- but not specifically systemd.**
`handleLidEvent` gates its actions on `currentSessionIsActive()`, so it will
not blank a session that is not the active one. That check runs through
`dbusInterface`, which speaks **both** `org.freedesktop.login1` **and**
`org.freedesktop.ConsoleKit` and uses whichever registers on D-Bus
(`onServiceRegistered`, `checkActiveSession` at `dbusInterface.cpp:374`):

- **systemd** -> logind. Tested on the Dell.
- **elogind** (Artix, Gentoo, many Devuan setups) -> the same `login1` path,
  including the lid-switch inhibitor at `dbusInterface.cpp:298`.
  **Measured on `ml350g6-01` (Devuan, elogind 255), 2026-11-13**, by
  issuing the gate's own calls read-only for the running tdepowersave:
  `GetSessionByPID` gives `session/c1`, its `Seat` is `seat0`, and
  `seat0`'s `ActiveSession` is `c1`, so `checkActiveSession()` returns
  true. `ListInhibitors` shows `TDEPowersave` holding a `block` on
  `handle-power-key:handle-suspend-key:handle-hibernate-key:handle-lid-switch`.
- **ConsoleKit2** (classic Devuan) -> the ConsoleKit branch. Works, and takes
  no inhibitor -- which it does not need, because without logind nothing else
  is claiming the lid switch to fight over.
- **none of the three** -> `checkActiveSession()` returns false, the session
  reads as inactive, and the lid actions do not fire. The one configuration
  where the feature silently does nothing.

**Two things are true and worth keeping straight.** None of the display-off
work added any systemd coupling: the split and the checkbox sit inside the
existing session gate and inherit its portability exactly; the session/seat
dependency is upstream's and predates all of it. And the ConsoleKit path,
while present in the source, is **not measured** -- there is no ConsoleKit on
any machine here -- so "works on ConsoleKit2" is built-for, not observed.
elogind, the other systemd-free route, is now observed (above). By the code
ConsoleKit2 should work too, given it is running and the session
registered; a ConsoleKit2 machine is what turns *should* into *does*.

**One distro-level caveat, not a code matter.** On a systemd-free box, make
sure nothing else -- an `acpid` lid script, another power manager -- is also
handling the lid, the same as anywhere. And the backlight write needs the
session to own `/sys/class/backlight` (a udev/ACL grant or the `video`
group); logind arranges it on seats, ConsoleKit setups usually via a udev
rule. If that permission is missing the backlight will not move while
everything else does.

## The autosuspend countdown ignores the user returning -- FIXED

**Fixed 2026-09-29** on `feat/lid-panel-off-r141x` (built and confirmed by
the holder 2026-09-30), the master twin carrying the same change. Reported
as: the machine suspends after the screen is woken by a mouse move, with a
countdown window that demands the Cancel button or it suspends anyway.

The inactivity monitor fires `inactivityTimeExpired` and then stops -- the
10-second check does not rearm after emitting. `do_autosuspendWarn` shows the
countdown, and from there nothing watches the X idle time, so moving the
mouse or pressing a key does not reach the countdown at all. The only way to
stop it was the Cancel button, which is precisely what someone is not
reaching for in the second after their screen lights up.

`autodimm` had already solved "the user is active again": a 1-second poll
(`startCheckForActivity` / `pollActivity`) that emits `UserIsActiveAgain`
when the idle time drops, used to re-brighten the display. That poll moved
**down into the shared `inactivity` base class**, so `autosuspend` -- until
now an empty subclass -- gets it for free; `autodimm` is unchanged in
behaviour, just relocated. `do_autosuspendWarn` now calls
`startCheckForActivity()` after showing the dialog, and `UserIsActiveAgain`
is wired to close the countdown. Because the dialog is `WDestructiveClose`,
closing it with time remaining emits `dialogClosed(true)`, which routes
through the existing `do_autosuspend(true)` cancel path -- stop, do not
suspend, restart monitoring -- exactly as the Cancel button does. The
`countdown` pointer is nulled there so a late activity poll cannot close a
dialog that has already gone.

Its own upstream PR, independent of the lid work it happens to share a
branch with; it wants extracting to a clean
`fix/autosuspend-cancel-on-activity` branch before submission.

**Run on master against TDE 14.2, 2026-11-13, without a suspend being
possible.** This machine is a shared server, so a cancel that failed
would really have suspended it. The run therefore sits in an
unprivileged mount and PID namespace. `/sys/power/state` and
`/sys/power/disk` are scratch files bound over sysfs, and `/dev/null` is
bound over `/run/dbus/system_bus_socket`. tdehw's `setPowerState()`
writes the sysfs node first and returns, so a suspend becomes the word
`mem` written into the scratch file, and logind cannot be reached at
all. The harness refuses to start unless it reads the scratch marker
back through `/sys/power/state` and finds no bus socket. Configuration:
a one-minute autosuspend with a 30 s countdown, in a private `TDEHOME`
on Xvfb `:9`. The mouse was moved 40 s in, with the countdown on screen
(screenshotted each time):

    patched, no activity          mem    the sandbox does suspend
    installed 14.2, mouse moved   mem    the bug: activity ignored
    patched, mouse moved          marker intact, countdown cancelled

The real `/sys/power/state` read `freeze mem disk` throughout. The
control is the installed `tdepowersave` (pre78), not `origin/master`
minus 0013, so it differs by the other twelve commits as well. None of
them touches the countdown.

## GTK applications opening a folder get Cervisia -- FIXED

**Fixed 2026-09-08** on `fix/directory-mime-default` (master) and
`fix/directory-mime-default-r141x` (stable). Verified end to end. Not
submitted upstream.

Anything outside TDE asking to open a folder -- `xdg-open`, `gio`, which is
what GTK programs use for "show in folder" -- got Cervisia, which then
reported that the folder is not a CVS folder.

**Nothing chose Cervisia.** With no default recorded for a type, the choice
falls to whatever sorts first in `mimeinfo.cache` among the desktop files
claiming it:

    inode/directory=tde-cervisia.desktop;tde-kfmclient_dir.desktop;

`cervisia` sorts before `kfmclient`. That is the entire mechanism. The
literal `%c` in the window title is the same leak from the other side: the
`Exec` line reads `cervisia -caption "%c" ...`, a TDE field code that the
non-TDE launcher passed through instead of expanding.

**The obvious fix is wrong.** Cervisia's `MimeType=inode/directory` looks
like a mistake for a CVS front-end, but Cervisia registers no service file
of its own -- checked -- so that line *is* how its KPart is registered, and
deleting it would take the CVS view out of Konqueror. Only three TDE
desktop files declare both a KPart service type and a MimeType, and the
other two, kaddressbook and kpovmodeler, are genuine applications claiming
types they really handle. Cervisia is the only one masquerading.

So the fix names the file manager rather than touching Cervisia: a
`tde-mimeapps.list` shipped by konqueror. The `tde-` prefix is what makes
it apply only when `XDG_CURRENT_DESKTOP` names TDE, leaving a machine
running another desktop alone. It installs into `applications/` rather than
`XDG_APPS_INSTALL_DIR`, which is `applications/tde` -- the specification
looks for the list beside the application directories, not inside them.

Verified by building into a staging prefix and putting it ahead in
`XDG_DATA_DIRS`, with a config home of its own so no user setting could
answer instead:

    with the staged tree     tde-kfmclient_dir.desktop
    without it               tde-cervisia.desktop

**On this machine**, the same result was reached immediately by adding one
line to `~/.config/mimeapps.list` under `[Default Applications]`; the
previous file is kept at `~/.config/mimeapps.list.before-tde-fix`. That is
a local override and is independent of the packaged fix.

## Files copied over sftp are dated 1970 -- FIXED, run on master

**Written 2026-11-12** on `fix/sftp-mtime` (master) and
`fix/sftp-mtime-r141x`, exported to `patch/tdebase/fix-sftp-mtime{,-r141x}/`.
Reported by beerssh with a reproduction against stock OpenSSH:
`kfmclient copy sftp://...` gave a byte-identical file whose mtime was
`1970-01-01 01:00:00 CET`, while file:// and fish:// copies kept theirs.

`stat()` and `listDir()` in `tdeioslave/sftp/tdeio_sftp.cpp` appended
the server's `createtime` as a second `UDS_MODIFICATION_TIME`, after the
real one. tdelibs' copy job (`tdeio/job.cpp`, `case
UDS_MODIFICATION_TIME:`) assigns on every matching atom, so the last one
wins. OpenSSH speaks SFTP v3, which has no creation time, so libssh
leaves it at 0. The fix reports it as `UDS_CREATION_TIME`, which the
copy job already reads, and only when `SSH_FILEXFER_ATTR_CREATETIME` says
the server sent one. That omits an unknown value rather than reporting
1970. The KDE4 slave this was backported from emitted the creation time
unconditionally. That was correct there only because it used the right
key. The line arrived with that backport in `fd94618b` (2022).

**The protocol premise is measured, not assumed (2026-11-12).** A private
`sshd` (OpenSSH 10.0, `internal-sftp`, running as the user on a loopback
port, from scratch) and a one-shot libssh 0.11.5 probe stat one file:

    sftp version 3
    flags 0x0000000f  CREATETIME bit clear
    mtime 1794497238  createtime 0          # mtime matches stat(1)

So against OpenSSH the old second atom was always 0, and the fix's guard
leaves it out.

**Compiled first (2026-11-12).** The patched unit compiles to an object
against the TDE 14.2 headers and the system libssh 0.11.5. A sabotaged
copy fails at the two changed identifiers.

**Run on master, 2026-11-13: the reproduction is fixed.** The slave was
built with the scratch root from *Compiling against TDE 14.2*, using
`-DBUILD_TDEIOSLAVES=ON -DWITH_SFTP=ON` and `make tdeio_sftp-module`.
cmake also needs `libtirpc-dev` unpacked into the root, because
`tdeioslave/` demands `rpc/rpc.h` whatever is enabled. The build
resolves against the installed libraries with no undefined symbol. One
file dated 2020-01-02 03:04:05 was then copied with `kfmclient copy
sftp://...` from a private sshd on 127.0.0.1:22722 (key auth,
`internal-sftp`), on `:9` with a private DCOP and `tdeinit`:

    installed 14.2 slave   1970-01-01 01:00:00   content identical
    patched slave          2020-01-02 03:04:05   content identical

Only `TDEDIRS` differed between the two runs: the patched run puts a
stage directory holding the built `tdeio_sftp.{so,la}` ahead of
`/opt/trinity`. The installed slave cannot produce the 2020 date, so the
second run did load the built one.

**`~/.ssh` was not touched, and how that was arranged is worth
reusing.** The slave writes `~/.ssh/known_hosts` for an unknown host and
reads `~/.ssh/config`. libssh finds home with `getpwuid`, so setting
`HOME` redirects nothing. The run therefore sits in an unprivileged
namespace:

    unshare -rm --pid --fork --kill-child --mount-proc bash -c \
        "mount --bind <scratch>/.ssh $HOME/.ssh && \
         exec unshare --user --map-user=$(id -u) --map-group=$(id -g) bash run.sh"

The outer namespace is root, so it may mount. `mount(8)` refuses an
unprivileged user even with the capability, so `--map-current-user`
alone fails. The inner one maps back to the real uid, so `getpwuid`
gives the real home with the scratch `.ssh` bound over it. The PID
namespace is the cleanup: tdeinit daemonises, and every process dies
with the namespace's init. The one thing it cannot reach is Xvfb's
`/tmp/.X9-lock` and socket. They hold a namespace-internal PID and were
removed by name.

## Compiling against TDE 14.2 without installing anything

**Measured 2026-11-12, and it changes what "not built" has to mean
here.** No TDE development package is installed and installing one needs
root. But the headers can be fetched without root: `apt-get download`, or
`curl` on a file named in the repo's own `Packages.gz`, then
`dpkg-deb -x` into scratch. Each file was checked against the SHA256
its index gives. The set needed is `tdelibs14-trinity-dev`,
`libtqt3-headers`, `libtqt3-mt-dev`, `tqt3-dev-tools` (`tquic`) and
`libdbus-1-tqt-dev`, all from `trinity-testing`.

Two traps, each paid for once:

- **The mirror's index names files it does not hold.** The Debian 13
  build of `tdelibs14-trinity-dev` pre433 is listed and 404s. The
  Ubuntu 25.04 build of the same version is there and was verified
  against the `plucky` index. The headers come from the same source, so
  they serve for a compile check. They are newer (pre433) than the
  installed library (pre343), so they do not serve for linking and
  running.
- **TQt wants the flags its own `.pc` declares**:
  `-DTQT_NO_ASCII_CAST -DTQT_NO_STL -DTQT_NO_COMPAT -DTQT_NO_TRANSLATION
  -DTQT_THREAD_SUPPORT -D_REENTRANT`. Without `TQT_THREAD_SUPPORT`, stock
  kdesktop_lock fails on `TQEventLoopThread`.

What each unit needs generated: `tdeconfig_compiler` (in the tdelibs dev
package) for `kdesktopsettings.h`, `tquic` for tdepowersave's `.ui`
headers, and empty stubs for `config.h` and the `.moc` includes. A stub
is safe for a compile check and useless for a link.

**The method is a pair and a sabotage.** Stock `master` is compiled first
as the control, in a fully stock tree, because a patch that changes a
header makes the stock `.cpp` fail for the wrong reason. Then the patched
file is compiled, and then a copy with one patch identifier renamed,
which must fail at exactly that name. Results, all on `master`:

    tdeio_sftp.cpp                   sftp mtime        compiles (object)
    tdehardwaredevices.cpp           form factor       compiles
    kdesktop/lock/lockprocess.cpp    FIFO, resize      compile, each
    tdepowersave, 7 units            13-commit series  compile, after a fix
    tdepowersave.cpp                 inhibit, alone    compiles
    tdm/backend/client.c             session class     compiles, USE_PAM on

**It found a real defect.** The master tdepowersave series was made by
cherry-picking from `r14.1.x`, and 0007 (the netcfgd profile) brought in
`#include <kstandarddirs.h>` and `<kprocess.h>`. Neither exists on
`master`, which renamed them to `tde*`. Stock `settings.cpp` compiles,
and the old series fails at that line. The series is re-exported with
the two includes corrected, and the corrected tree differs from the old
in exactly those two lines. So the master series would have broken the
build. Nothing else had looked, because master could not be built where
the series was made.

tdm's `client.c` needed two more things: `libpam0g-dev` the same way
(`apt-get download`, hash checked against apt's record), and `config.ci`,
which `tdm/confproc.pl` generates from `config.def`. Its fix sits inside
`#ifdef USE_PAM`, the block a default build skips (finding 2's "build
that proved nothing"). So the sabotaged copy is what shows that block
was compiled: it failed at the patched line.

**The `r14.1.x` line, compiled against 14.1.7 headers (2026-11-13).**
That code does not compile against 14.2 headers, by design. The series
built on the Dell were compiled there. The newer `-r141x` exports were
not, until the `trinity-r14.1.x` repository's own index supplied the
dev packages: `tdelibs14-trinity-dev`, `libtqt3-mt-dev`,
`libtqt3-headers`, `tqt3-dev-tools` and `libdbus-1-tqt-dev`, each at
14.1.7 and hash-checked. The 14.1 line adds one trap. Its TQt headers
are `ntq*.h`, and the `tq*.h` names tdelibs includes come from
`libtqtinterface-dev` under `usr/include/tqt`, with the dbus headers
under `usr/include/dbus-1-tqt`. Each changed unit was compiled
syntax-only, stock and then patched, and then with one patched
identifier renamed, which must fail at that name:

    tdeio_sftp.cpp           sftp mtime            compiles, sabotage fails
    konq_operations.cpp      XDS drops             compiles, sabotage fails
    tdehardwaredevices.cpp   form factor           compiles, sabotage fails
    tdepowersave.cpp         inhibit, standalone   compiles, sabotage fails
    configuredialog.cpp      lid series with the   compiles, sabotage fails
                             amended 0007

Stock `configuredialog.cpp` fails against the series' `.ui` header, as
it did on master, so its control is the sabotage alone.

### The master tdepowersave series, linked and run (2026-11-13)

The whole 13-commit master series was built with its own cmake. The
build used no root and installed nothing. It ran against the TDE 14.2
libraries installed on this machine, and that run found a defect in
0007 that the Dell could not have shown.

**Building.** Fetch `tde-cmake`, `tdelibs14-trinity` and
`tdelibs14-trinity-dev` (Ubuntu pre433; the Debian file still 404s),
`libtqt3-mt`, `libtqt3-mt-dev`, `libtqt3-headers`, `tqt3-dev-tools`,
`libdbus-1-tqt-dev` and `libdbus-1-dev`. Take each from the repo's
current `Packages.gz`, not apt's lists: those are stale and 404 without
an `apt update`. Check each against its index SHA256, then `dpkg-deb -x`
them into one scratch root. Four things then let cmake use that root:

- a `tde-config` stand-in that answers `--install include|lib|cmake`
  from the root and passes everything else to the installed one;
- a copy of `tdelibs.cmake` with `/opt/trinity/` rewritten into the root;
- `PKG_CONFIG_SYSROOT_DIR` set to the root, with `libdbus-1-dev` unpacked
  there too, because the sysroot prefixes even the system's
  `-I/usr/include/dbus-1.0`;
- `-DTDE_CMAKE_TEMPLATES`, `-DTDE_CMAKE_MODULES` and
  `-DINTLTOOL_MERGE_EXECUTABLE` pointing into the root's
  `usr/share/cmake-3.31`.

`make -j8` then builds every target.

**Linking against what is installed.** `ldd -r` on
`libtdeinit_tdepowersave.so`, with `LD_LIBRARY_PATH=/opt/trinity/lib` so
the installed pre343 libraries win over the build's RUNPATH, reports no
undefined symbol. As a control, a stub library calling a missing
function is reported undefined by the same check. So the series built
against the pre433 headers runs on the pre343 libraries this machine
has.

**Running it.** Xvfb on `:9`, `dcopserver --nofork`, a private `TDEHOME`
and `dbus-run-session`, as in `test/inhibit-chain/`, so nothing touches
`:0` or the live DCOP. `/proc/<pid>/maps` shows the installed
`libtdecore` with the built module. tdepowersave registers on DCOP and
answers `currentScheme` (`Performance`). `openConfigureDialog` returns
true and the settings dialog appears, and the process is still running
when the harness tears it down. The only DCOP calls made were
`disableAutosuspend true`, `currentScheme` and `openConfigureDialog`,
never a suspend.

**The defect it found: 0007 drew the Networking page over the first
scheme page.** On a machine without `ncfg`, `setIcons()` calls
`tB_scheme->removeItem(networking)`. TQToolBox's `removeItem()` neither
deletes nor hides the page. It reparents the page onto the toolbox at
(0,0), and the page is then drawn there over "Screen Saver and DPMS":
the "Network profile:" label and combo cover that page's first three
rows. The Dell had netcfgd installed, so the branch that removes the
page never ran there. The fix hides the page after removing it. It is
hidden rather than deleted, because the later uses of the combo call
`ncfgAvailable()` again, and that could become true while the dialog is
open. The screenshot before the fix is the control, and the one after
shows the page clean. A second run with a stand-in `ncfg` on PATH, which
only prints two profile names, shows "Networking" as the last toolbox
item. So the other branch still works.

0007 is amended on both lines, with the same six lines (compared
mechanically), and the later commits are replayed. In the re-export
only 0007 changed, plus hunk offsets in 0011. **0007 carries the
holder's sign-off from before this change.** Confirm it still holds,
as with PR 12.

**Not reached:** the lid paths (this machine has no lid), DPMS (Xvfb has
none), and the tray, which needs a system tray on the nested display.

**Static checks add nothing against stock (2026-11-13).** The master
series was built with `-Wall -Wextra` beside stock `origin/master`, and
both give the same 47 warnings by file and message. cppcheck
(`--enable=warning,performance,portability`) gives the same 26 findings
for both. The same holds for the three changed tdebase files: the lock
FIFO and resize fixes, the sftp fix, and the XDS drop. cppcheck needs
`-Dslots= -Dsignals=protected -DTQ_OBJECT=` and no `.moc` on the include
path. Without those it stops on `unknownMacro` or a `.moc` `#error` and
skips `screen.cpp`, `tdepowersave.cpp` and every file including their
headers, while still reporting a tidy, equal count. An out-of-bounds
write planted in `screen.cpp`, `konq_operations.cpp` and
`lockprocess.cpp` was reported each time, so the zeros cover the
series' own code.

### The lock FIFO fix, built and run on master (2026-11-13)

The same root drives tdebase. With `-DBUILD_KDESKTOP=ON
-DBUILD_LIBKONQ=ON` and nothing else, `make kdesktop_lock` builds the
locker on `origin/master` with the FIFO and resize fixes applied. Both
the stock and the patched locker were run with `--dontlock` on `:9`,
with a private DCOP and `TDEHOME`.

    stock (installed 14.2)  Warning: unable to create control socket
                            '/tmp/tdesocket-global/kdesktoplockcontrol-9'
    patched                 prw------- kdesktoplockcontrol-9
                            prw------- kdesktoplockcontrol_out-9
                            in /tmp/tdesocket-funk, both open in the process

So finding 1 is live on this machine, and the fix works against TDE 14.2
as it did on 14.1.6. The run left both FIFOs in the live user's socket
directory, because the locker was killed rather than unlocked. They are
named for display 9, so they cannot collide with `:0`'s, and they were
removed by name afterwards. The resize bound was compiled but not
exercised.

## The Displays module can mirror -- IMPLEMENTED, run on master

Finding 8's policy, mirror-crop, applies correctly from a profile, but
the Displays module could not make one. Its layout rules forbid overlap,
and it has no clone mode. That also means pressing Apply on an
arrangement mirrored outside TDE pulled it apart. TDE could not mirror a
projector either, which is a gap well beyond the holder's laptop.

**Written 2026-11-18** on `feat/displayconfig-mirror` (master,
`5dfeaf02a`), backported as `-r141x` with identical hunks, and exported
to `patch/tdebase/feat-displayconfig-mirror{,-r141x}/`, PR 17.

**The design, and why.** A new box, "Mirror the primary monitor onto
this monitor", sits under the primary and extend boxes. A mirror is
defined as a non-primary, active monitor at the primary's position:

- the profile format gains no field, so profiles stay readable by stock
  TDE, which applies them correctly;
- an arrangement mirrored outside TDE is recognised and shown ticked;
- each monitor keeps its own resolution, so a smaller one shows the
  primary's top left. That is the holder's mirror-crop exactly, and it
  is what `xrandr` does with two outputs at one position.

The layout rules and dragging skip a mirror. Unticking puts the monitor
to the right of the primary. Rejected: a separate stored "mirror" flag,
which would need a format change and leave stock TDE misreading the
profile. Also rejected: scaling to a common resolution, which the
holder ruled out on 2026-10-02.

**Run** with `test/hotplug-rules` (`make mirror-ui`). The module was
built from the branch by `build-kcm.sh` against the installed TDE, with
the DCOP skeleton written by hand because `dcopidl` is not installed.
It was driven by `xdotool` under `tdecmshell` on the dummy server, with
the confirmation accepted and the result read after its revert timer.
Ticking the box mirrors. An existing mirror shows ticked and survives
Apply, where the stock module moved the primary to `+0+592`.
Unticking restores side by side. The table is in the test's README.
The stock module also showed finding 14 in the real UI: it left
"primary" unticked on the output RandR names primary.

The `r14.1.x` twin was syntax-compiled against 14.1.7's headers,
using the 14.2 `tquic`'s header for the `.ui`. It had no errors, and a
planted error in the new slot was reported. It has not been run.

## Konqueror accepting XDS drops -- IMPLEMENTED, run on master

Asked for from beerssh on 2026-11-11 and marked optional by the asker.
XDS (X Direct Save, `XdndDirectSave0`) lets a drag source that has no
local file yet, such as an archive member or a remote file, ask the file
manager for a destination at the drop and write the file itself. File
Roller and Ark send it, and Dolphin, Thunar, PCManFM and Nautilus 3
accept it. Stock Konqueror does not recognise the type: it asks the
source for `text/uri-list`, gets nothing, and saves nothing.

**Written 2026-11-13** on `feat/konqueror-xds` (master), backported as
`feat/konqueror-xds-r141x` with an identical change, and exported to
`patch/tdebase/feat-konqueror-xds{,-r141x}/`. It was held back until the
repairs were done and something here could build it. The scratch root
under *Compiling against TDE 14.2* now can.

**Where it lives, and why there.** `KonqOperations::doDrop()` is the one
drop path every libkonq view goes through, and KDE 4's libkonq handled
XDS in the same place, so that is the prior art followed. One file-local
helper runs first:

- read the proposed name from `XdndDirectSave0` on the window that owns
  `XdndSelection`, as 8-bit text only;
- keep only its last path component, so the source cannot choose the
  directory;
- ask before replacing an existing file;
- write back `file://<host>/<path>`;
- convert the `XdndDirectSave0` target through `TQDropEvent::encodedData()`.

TQt exports no XDND state, and none is needed: the protocol makes the
drag source the selection owner, and TQt's own conversion carries the
request. `S` notifies the directory views through `KDirNotify`. `F`
falls through to the existing paths, which take
`application/octet-stream`. `E` is reported with
`KMessageBox::queuedMessageBox`. That box was first written modal, and
the run showed it holding the source waiting for `XdndFinished` behind
the dialog. Only local directories are offered, as the file URL
requires. No header changes, so there is no ABI question.

**Tested end to end on master against the installed 14.2**, with
`test/xds-drop/`: a small Xlib XDS source and a harness that runs
konqueror on `:9` in a PID namespace. Built `libkonq` is taken ahead of
the installed one through `LD_LIBRARY_PATH`, which
`/proc/<pid>/maps` confirms:

    installed libkonq     accepted, asks for text/uri-list, no file
    patched libkonq       source answers S, file saved in the directory
    name "../escape.txt"  saved as dropdir/escape.txt, nothing above it
    source answers E      drop finishes, message queued, no file
    source answers F      falls through to the ordinary paths
    name as format 32     declined, ordinary paths, no file

**Not exercised:** the overwrite question, a real XDS source such as
File Roller (none is installed), and the `r14.1.x` build. Whether
upstream would take it is unasked. It would be its own pull request,
PR 13.

## Deploying the fixes on this machine

Built as Debian packages rather than copied binaries, so the package
manager keeps track. Local versions carry a `+lockfix2` (tdebase) / `+lidfix3`
(tdepowersave) suffix, which sorts above the repository's `+0` -- so apt will not silently
undo them, and a genuine 14.1.7 from upstream will supersede them when it
appears.

Built from `scratch/pkg2/`, patched from the `r14.1.x` branches. Three
packages carry the fixes:

    tdepowersave-trinity   +lidfix9    the docked lid: configurable lock and
                                   action when docked, lid options shown by
                                   lid presence not form factor, panel switch
    kdesktop-trinity       +lockfix2   the control FIFO and the resize loop
    tdm-trinity            +lockfix2   the session class

### Installing those three would have removed nine

**apt answered the three-package form by proposing to remove nine other
packages**, konqueror and the `tde-trinity` metapackages among them. The
cause is that a Debian source package's binaries pin each other by exact
version, and five of tdebase's thirty-two installed outputs do:

    $ dpkg-query -W -f='${Depends}' konqueror-trinity
    ... kcontrol-trinity (= 4:14.1.6-0debian13.0.0+0+lockfix2) ...

A locally-built kcontrol therefore leaves the archive's konqueror with a
dependency nothing satisfies, and apt's answer to that is removal. The
count is re-derivable with

    for p in $(dpkg-query -W -f='${Package} ${Version}\n' \
                   | awk '/\+(lock|lid)fix2/{print $1}'); do
            dpkg-query -W -f='${Depends}' "$p" | grep -q '(= 4:14\.1\.6' \
                    && echo "$p"
    done

The answer is the closure: install the locally-built version of every
binary from that source **that is already installed**.
`tool/make-install-list.sh` computes it from dpkg and the built directory,
rather than from a list somebody keeps by hand:

    tool/make-install-list.sh scratch/pkg2 +lockfix2 +lidfix2
    cd scratch/pkg2 && sudo apt install $(cat install-list.txt)

It writes `install-list.txt` and **exits non-zero naming any package that
is installed but was not built**, which is the case that would otherwise
reintroduce the removals quietly. It matches `_all.deb` as well as
`_amd64.deb`: three of tdebase's outputs are `Architecture: all`, and a
glob for one architecture drops them without saying so.

So konqueror, konsole and kicker are rebuilt and replaced after all. That
is out of proportion to two bug fixes and it is not a choice -- it is what
keeping the versions in step costs.

### What is installed

Thirty-two packages, measured rather than remembered:

    dpkg-query -W -f='${Package} ${Version}\n' | grep -E '\+(lock|lid)fix'

31 at `+lockfix2` and `tdepowersave-trinity` at `+lidfix9`.

**The reboot is done -- 2026-09-17; what it showed is at the foot of
this section.** The baseline below was taken first so the run afterwards
would mean something. Measured 2026-09-15: installed 2026-09-07 15:43, machine last booted
2026-09-06 21:52 and up since. What was confirmed in production on the 6th
is fix set **1**, installed at 21:46 and booted into six minutes later. So
a reboot exercises, for the first time at boot, kdesktop_lock's resize
bound, a tdm binary that has never started a session, and tdepowersave
with the panel-off machinery compiled in.

`switchOffPanelOnLidClose` is unset in `~/.trinity/share/config/
tdepowersaverc`, so the compiled default of false applies and the acting
path stays untested -- `ignoreLidCloseWhenDocked` is likewise unset and
defaults true, so the docked behaviour is live. Turning the panel switch
on deserves its own reboot rather than riding along with this one.

#### The baseline, taken 2026-09-16 before the reboot

So that the run afterwards means something. Method: `tool/verify-fixes.sh`,
`loginctl show-session c1`, and `grep -ac` on the session log -- `-a`
because ugrep skips a file it decides is binary and this one is 14 MB of
eight days.

    verify-fixes.sh                pass=4 fail=0 unknown=0
    session c1                     Class=user CanLock=yes Type=x11
    control FIFOs                  2, both dated 09-06 21:58
    'unable to create control socket'  0 in this session's log
    BadWindow in .xsession-errors  1037, over 8 days and 14358672 bytes
    outputs connected              eDP-1 and DP-1

The running binaries are **fix set 1** -- installed 09-06 21:46, six
minutes before that boot -- while the disk holds set 2. That is what the
reboot changes.

**And the verifier cannot tell the two sets apart, which is the thing to
know before reading its output.** It checks the session class, the FIFOs
and a string in the tdepowersave binary, and all three are set 1's work;
it answered `pass=4` before the reboot and will answer `pass=4` after,
whatever set 2 does. A green run afterwards therefore says set 1 still
holds and says nothing about the resize bound.

**What does exercise set 2 is locking the screen and then changing the
display topology** -- plug or unplug the USB-C display with the screen
locked. That is the path `kdesktop_lock`'s resize retry bounds, and it is
also the USB-C hang's own reproduction, so the two tests are one act. DP-1
was connected when this baseline was taken, so the topology can be changed
in either direction.

#### After the reboot (2026-09-17)

Booted 17:06 into fix set 2 as it then stood (`+lockfix2`, `+lidfix2`);
tdepowersave went to `+lidfix3` later the same day, after the defect below
surfaced. A text console was confirmed first; graphical login came up and
nothing failed to start.

`verify-fixes.sh` was not the instrument that mattered, for the reason
given above -- it reports on set 1's work, which held. What the reboot
actually surfaced was two things it could not see: the display arrangement
reset to the driver default (finding 8), and docked lid-close still locked
(finding 4's lock-path defect), which `+lidfix3` then fixed and the
copyright holder confirmed.

**The kdesktop resize bound (`+lockfix2`) is still unconfirmed at boot.**
It needs a lock followed by a display-topology change, and its give-up
warnings have not appeared in the session log this boot. It is the one
part of set 2 not yet exercised.

### The risk, and the way back

**tdm is the display manager.** If a broken one is installed there is no
graphical login at next boot. **Confirm a text console works before
rebooting** -- Ctrl+Alt+F2, log in there -- because that is the recovery
path, and finding out it does not work after the reboot is the bad order
to learn it in.

**kdesktop_lock guards the locked screen.** A broken one means a lock that
cannot be dismissed. Same recovery: a text console, then
`pkill kdesktop_lock`.

**The revert this section used to give does not work**, and a recovery
path that fails is read at the worst possible moment. It was

    sudo apt install --reinstall tdm-trinity kdesktop-trinity tdepowersave-trinity

on the reasoning that `--reinstall` names the archive version rather than
the locally-built one. It does not. Simulated against the machine as it
stands:

    Reinstallation of tdm-trinity is not possible, it cannot be downloaded.
    Reinstallation of kdesktop-trinity is not possible, it cannot be downloaded.
    Reinstallation of tdepowersave-trinity is not possible, it cannot be downloaded.

`--reinstall` fetches the version that is *installed*, and `+lockfix2` is
in no repository. It also named three packages, which is the same mistake
as installing three.

What does work names the archive version explicitly and downgrades the
whole set, deriving it from what is installed rather than from a list:

    list=$(dpkg-query -W -f='${Package}\t${Version}\n' \
               | awk '/\+(lock|lid)fix2/{sub(/\+(lock|lid)fix2$/,"",$2);
                                         print $1"="$2}')
    sudo apt install --allow-downgrades $list

Simulated with `apt-get -s`, which needs no privilege: **32 downgraded, 0
to remove.** The archive version is reachable -- `apt-cache policy
tdm-trinity` shows `4:14.1.6-0debian13.0.0+0` at priority 500 from
`mirror.ppa.trinitydesktop.org` -- so the way back does not depend on
anything in this tree surviving.

### Verifying afterwards

`tool/verify-fixes.sh` reads logind, the socket directory and the session
log, changes nothing, and runs once. Run it after a reboot, and again after
locking the screen once.

**It was run against the unpatched system first and reported three
failures**, which is what makes a later pass worth anything: `Class=greeter`,
`CanLock=no`, and a `tdepowersave` binary with no `ignoreLidCloseWhenDocked`
in it. A check never seen to fail is not evidence.

It picks the session from `XDG_SESSION_ID`, falling back to the row with a
real seat. The first version scanned for the user's sessions and took the
first, which is the systemd user manager -- `Class=manager`, `CanLock=no`
whatever tdm does, and indistinguishable from the bug being tested for.

### Verification state, 2026-09-18

The tdepowersave work stands at `+lidfix14` (installed) and the tdebase
work at `+lockfix2`, installed. What is confirmed, and what is only built:

**Confirmed by running it:** the FIFO and session-class fixes, in
production since 2026-09-06; docked lid-close no longer locking
(`+lidfix3`); the lid settings being visible in the dialog
(`+lidfix5`) plus every dialog since -- the 3-state lock combo, the
reordered Button Events, the per-scheme Networking page -- by rendering
the actual generated dialog headlessly; and, on `+lidfix10`, the
display-off split's **alone** path in inhibit mode -- with the inhibit
toggle on, closing the lid on the single display now powers the panel off
(DPMS) where before inhibit skipped it and it stayed lit, and the machine
stays awake. Confirmed by the holder 2026-09-24. Two more confirmed by the
holder since: the `lidDisplayLightOnly` backlight-only checkbox
(`+lidfix12`/`+lidfix13`, once its Apply signal was wired), ticking it and
closing the lid dims the backlight without reconfiguring the display; and
the autosuspend countdown now cancelling when the mouse moves (`+lidfix14`,
confirmed 2026-09-30), where before it demanded the Cancel button; and
finally, on a two-display setup 2026-10-02, the **docked display-off** path
-- lid close disables the internal output while the external stays lit, with
no lock or suspend, the disable proven ours rather than the kernel's, the
light-only backlight restore working, and the **docked lock**
(`lockOnLidCloseWhenDocked`) bringing the lock screen up on the external
while the internal stays off (see *Verified on the real two-display setup* under the
display-off section for the method, and for two reported symptoms that
turned out to be test-churn, not bugs).

The **netcfgd per-scheme profile (finding 10) is verified too, 2026-10-02**:
with `ncfg` 0.1.0 present and its only profile `offline`, a scheme
(`Powersave`) was armed with `NetworkProfile=offline`, and switching to it
via `dcop tdepowersave tdepowersaveIface do_setScheme Powersave` flipped
`ncfg profile get` from "no profile chosen" to "offline". So `do_setScheme`
-> `do_setActiveScheme` -> `applyNetworkProfile` -> `ncfgProfileSet` works end
to end. The test key was removed; `ncfg`'s runtime profile stays `offline`
(it has no unset subcommand), a harmless runtime state, not a config.

**Built and wired, not yet exercised live** (what remains): the lock-on-lid
combo on a genuinely non-docked machine (the external unplugged), which
needs a lid. The inhibit toggle's *idle* half, once listed here, was run on
2026-11-13 on master with suspend sandboxed (finding 11).

**Needs an external display, so unverified:** only finding 8's *automatic*
mirror-crop policy. Since 2026-11-18 that is a configuration of TDE's
own display profiles and hotplug rules, not code still to write. Every built docked path -- display-off,
light-only, docked lock -- is now verified above.

`verify-fixes.sh` checks only the original three fixes; the combo,
`hasLid`, the netcfgd page and the inhibit toggle are verified as above,
not by that tool.

## Open questions

- When our packages go into debrepo (2026-12-17). The holder said yes for
  kmix, and then that the ml350 gets all of them just before its next reboot.
  It upgrades from debrepo, so publishing waits for that. Until then an
  upgrade of acemagic-s1 or funklapthai takes Trinity's next versions over
  ours.
- Whether the tdepowersave **lock layer** is patched or replaced. Findings
  4 and 5 are defensible upstream fixes; swapping DCOP for logind is the
  opinionated change that may not be welcome upstream, and it is the one
  decision that could turn this from a patch set into a fork.
- Whether the greeter-class fix belongs in `doPAMAuth()` or in tdm's
  separation of greeter and user PAM handles. **Settled 2026-11-12, from
  prior art: the fix as written is right.** GDM sets
  `XDG_SESSION_CLASS=greeter` only on the PAM handle of its greeter's own
  service (`gdm-launch-environment`, `daemon/gdm-session-worker.c`), and
  leaves user sessions to pam_systemd's default of `user`. LightDM gives
  each session child its own handle and treats `greeter` as that
  session's alone (`src/session-child.c`). In both, "greeter" belongs on
  a handle that opens the greeter's own logind session. tdm's greeter has
  no PAM session, so the class must not be set on the only handle there
  is, and setting `user` before `pam_open_session()` is what the fix
  does. A separate greeter handle would be a different feature,
  registering tdm's greeter with logind as GDM and LightDM do, not a
  correction of this one.
- Which of the two `### What is and is not tested` headings keeps the
  name. **Settled 2026-11-12: neither does.** They covered different
  subjects, so each is named for its own: *What the probe reaches, and
  what needs a real lid* (panel-off, `test/docked-detect/`) and
  *Verified on the real two-display setup* (the `+lidfix10` display-off
  split). That was the docs gate's one finding, and `make style` is green
  again.

- Whether the `hooks:` target should ask git where the hooks live.
  **Settled 2026-11-12: it does**, in the form `claude-guidelines` settled
  on 2026-09-03 (`git rev-parse --git-common-dir`, with git's absence and
  a non-repository each named). The old recipe was measured failing in a
  linked worktree (`.git/hooks/commit-msg: Not a directory`), and the new
  one installs into the common directory from the same worktree. This
  tree missed that pass because it was listed as private after it, and
  `sync.py` spreads files, not Makefile recipes.

## Corrected readings, kept so they are not repeated

- **A clean build failing on `tdeprocess.h` / `tdeApp` does not mean the
  TDE install changed.** It means the checkout is on a `master`-based
  branch. Upstream `master` modernised these names to the `tde*` spelling;
  the `r14.1.x` line this machine's R14.1.6 matches kept the `k*` spelling
  (`kprocess.h`, `kglobalaccel.h`, `kuniqueapplication.h`, `kapp`,
  `KUniqueApplication`). A `feat/*-r141x` branch builds cleanly here; its
  `feat/*` twin does not, and that is the branch giveaway, not an
  environment fault. Confirmed 2026-09-30 after an hour spent "adapting"
  the source before noticing the wrong branch was checked out.
- **A resident `kdesktop_lock --internal <pid>` sitting in `sigsuspend` is
  not hung.** It was first read here as a stuck locker. `kdesktop/lock/main.cpp:392-455`
  shows `--internal` is the pre-spawned helper: it signals kdesktop it is
  ready, then waits on `sigsuspend` for SIGUSR1. That is its idle state.
- **`git log r14.1.6..origin/master` is not "what is new".** See *How we
  work with upstream* above.
- **`ps ... | grep -E 'git|curl|apt'` matches `-caption`.** An orphan sweep
  here reported kmix and kcontrol as candidates for that reason alone.
- **A host called `scm.` was assumed canonical over one called `mirror.`,
  on the strength of the names and one matching HEAD.** Both wrong: the
  mirror is the live instance. One matching HEAD on one repository is not
  evidence that two hosts agree -- tdepowersave matched and tdebase did
  not, and the check that would have separated them, comparing the ref
  lists, cost one command. Upstream's README named the right host all
  along and was read past.

## Standing constraints

- **Nothing on the running desktop is changed without asking.** No config
  edits, no `loginctl lock-session`, no lock test: with the locker in its
  current state, a lock that cannot be dismissed locks the user out of the
  machine this work happens on.
- The upstream clones are never reset or checked out by any target here.
  `make upstream` clones what is missing and fetches what is present.
