# Does a program dcopserver rejects take over the session's tdeinit?

A TDE program started without `XDG_RUNTIME_DIR` looks for its ICE cookies
in `~/.ICEauthority` instead of the session's, and dcopserver rejects it.
`TDEApplication::dcopFailure()` takes the failure to mean nothing is
running and runs `tdeinit --suicide`, which tells the session's tdeinit
to terminate, takes its sockets, is rejected in turn and exits. The
session is left with two sockets refusing connections and no
tdelauncher (project.md, *tdelauncher lost its socket*).

`harness.sh` starts a session on nested display `:9` (Xvfb, then
`tdeinit`), runs `kdialog` once with the session's environment and once
without `XDG_RUNTIME_DIR`, and asks whether tdeinit's sockets still answer
and tdelauncher is still on DCOP. With `COLD=1` it starts no session and
asks whether kdialog starts one, which the fix must not break.

    make test                  # startKdeinit() from ../../tdelibs, preloaded
    make test TDELIBS=/path    # another clone or worktree
    make control               # the installed TDE, nothing preloaded
    make clean

`make test` extracts `startKdeinit()` and the helpers above it from the
clone as checked out, builds them into `out/shim.so` and preloads it into
kdialog only. libtdecore calls `startKdeinit()` through its PLT, so the
shim replaces that one function. It exits 0 if the session survived, 1 if
it was taken over and 2 if the run proves nothing (no session came up, or
kdialog crashed). The shim fetches the TQt headers into `out/`; nothing
is installed and no root is needed.

The harness runs inside unprivileged user, mount, PID and network
namespaces with a private `/tmp` and `HOME`, so everything it starts dies
with it and nothing reaches the live session's sockets, DCOP or cookies.
Bound it with `timeout -k`, as the Makefile does: the shell inside is the
namespace's init and ignores SIGTERM.

## Result, 2026-12-13 (TDE 14.2 preview, tdelibs pre456 = `68c65cd4b`)

    library                        cold start        rejected kdialog
    installed                      starts tdeinit    taken over
    shim from stock master         starts tdeinit    taken over
    shim from the fix branch       starts tdeinit    session survives

"Taken over" is both sockets refusing connections, no tdelauncher on
DCOP and no tdeinit running, with `Shutting down running client` and
`Communication error with launcher` in the log, the signature of the live
event of 2026-12-10. The stock shim reproducing the installed result is
what says the shim does not mask the fault.

**The shim must be built with the installed library's layout.** Built
with `__TDE_HAVE_TDEHWLIB` undefined, `TDEInstance` is a pointer short,
and the stock `startKdeinit()` corrupted the heap at its first
`TDEInstance` and crashed kdialog before reaching tdeinit. That read as a
pass. The Makefile defines it, and the harness refuses a run in which
kdialog crashed.
