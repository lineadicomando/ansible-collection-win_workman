# Reading what Windows servicing does

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md). The cases are
those of [wim](wim.md) (report of 2026-12-10): read that file's context first.

## `servicing_state`: the pending check, Windows Update installs, the deep cleanup

**Priority:** P2 — three states that mattered in production and the probe cannot see  
**Status:** proposed 2026-12-10 at `9ba60c7` (v0.16.0), code read

`roles/pkg_utils/files/servicing_state.ps1` reads: an automatic repair open since boot
(Setup 1013/1014), TiWorker over 2 minutes with CBS.log written in the last 5 (its
`LastWriteTime` only, not its lines), dism/DismHost/sfc, RebootPending and pending.xml.

What to add, read-only:

1. **`pending_check`**: the last `Set pending store consistency check` in CBS.log since
   boot with no AutomaticCorruptionRepairTool session closed after it. Read only the
   tail (shared read, last ~2 MB). Reported apart, like `reboot_pending`: it does not
   make `busy` true. It tells the caller that the next boot will start an automatic
   repair (and that a `wim-scan` just armed it).
2. **A Windows Update install in progress**: `Microsoft.Update.Installer.IsBusy`, or an
   UpdateAgentLCU client open in CBS. An install that has just started has no TiWorker
   older than 2 minutes yet. Check that the COM call works from a network logon (the
   WUA refuses downloads to it, see `act_repair.yaml`).
3. **A deep cleanup in progress**: a CBS session of client CbsTask or Arbiter with
   `Maint: Deepclean` or `Scavenge: Begin` and no `Scavenge: Completed` after it; busy,
   even with a young TiWorker.
4. For each reason: process or CBS client and since when (`since` covers part of it).

Test on a VM: `wim-scan`, then `servicing_state`: `pending_check` at the scan's time;
empty after a reboot whose automatic repair ended (1014). Item 3: start
`\Microsoft\Windows\Servicing\StartComponentCleanup` by hand and read during and after.

## `wim-history`: what Windows did to the store, and when

**Priority:** P2 — answering "was it our run?" took five ad-hoc read-only runs (one over
20 minutes on a day of CBS logs), and on two PCs the hour needed was already in `.cab`
archives  
**Status:** proposed 2026-12-10

A read-only action (or a field of `wim-scan` when the store is not Healthy) summarising,
from a date on, CBS.log and `CbsPersist_*.log` (the `.cab` ones expanded to a temporary
folder) and the Setup log:

1. CBS sessions by client and time: Arbiter, CbsTask, UpdateAgentLCU,
   WindowsUpdateAgent, DISM, AutomaticCorruptionRepairTool;
2. deep cleanups: `Maint: Deepclean` with the packages removed (`Trying to
   prune/uninstall package …`, `packages pruned/removed`), `Scavenge: Begin/Completed`
   with the disposition;
3. for each component `wim-scan` reports damaged: the first log line naming it after the
   last Healthy scan, and the last write time of its WinSxS folder;
4. reboots (1074 with the requesting process, 6005/6006) and Setup 1/2/4 and
   1013/1014/1015 in the same span.

One line per event, capped (e.g. 200), so a run on 30 hosts stays readable. One parser
in `pkg_utils/files/` shared with the `wu` report below.

Test: on a VM, `StartComponentCleanup` by hand and a reboot, then `wim-history` from
before: the session, the cleanup and the reboot in order; once more after the logs
rotated into a `.cab`.

## `wu-run`: report what Windows did during the run

**Priority:** P2 — 0x80240016 on 8 PCs while on 6 of them Windows was removing packages
from the store; nobody knew until the scan the next day, and the run was blamed first  
**Status:** proposed 2026-12-10, after `wim-history` (same parser)

In `win_workman_wu_report`, for the span of the run: installs started by Windows, not
by the run (UpdateAgentLCU, Setup 1/2/4 with the KB); deep cleanups and the packages
removed; a line `windows_servicing_during_run: [...]` and, after a deep cleanup, the
warning "Windows removed packages from the store during the run: run wim-scan".

Test: on a VM with the pause expired and a new cumulative, start `wu-run` while Windows
installs on its own; the report lists the UpdateAgentLCU install.

## Reboots from outside Ansible during servicing (Veyon)

**Priority:** P3 — documentation  
**Status:** proposed 2026-12-10

A teacher restarted a class twice from the Veyon console (1074 by `veyon-server.exe` for
SYSTEM) during the automatic maintenance's deep cleanup, 6–11 minutes after it began.
Not the cause of the damage (a host whose cleanup ran undisturbed had it too), but the
same situation as a `restart` held by servicing (handled by the role since v0.18.0), outside the runs. In `docs/roles/catalog/veyon.md`:
a restart or shutdown from Veyon does not check Windows servicing. Look whether Veyon
can replace its built-in restart with a custom command that reads `servicing_state`
first; if not, a note for teachers.
