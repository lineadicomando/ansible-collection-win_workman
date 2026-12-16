# Reading what Windows servicing does

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md). The cases are
those of [wim](wim.md#context): read that context first.

## `servicing_state`: the pending check, Windows Update installs, the deep cleanup

**Priority:** P2 — three states that mattered in production and the probe cannot see  
**Status:** proposed 2026-12-10; none of the three in the probe (checked 2026-12-16)

`roles/pkg_utils/files/servicing_state.ps1` reads: an automatic repair open since boot
(Setup 1013/1014), TiWorker over 2 minutes with CBS.log written in the last 5 (its
`LastWriteTime` only), dism/DismHost/sfc, RebootPending and pending.xml. Each reason
carries its start time, and the process ones (TiWorker, dism, sfc) their process; the
automatic-repair one has no process name (add AutomaticCorruptionRepairTool). The probe
also drives the busy retry of `wu-run` (`servicing_wait`).

What to add, read-only:

1. **`pending_check`**: the last `Set pending store consistency check` in CBS.log since
   boot with no AutomaticCorruptionRepairTool session closed after it; read the tail
   only (shared read, last ~2 MB). Reported apart like `reboot_pending`, not `busy`: the
   next boot will start an automatic repair (a `wim-scan` arms it).
2. **A Windows Update install in progress**: `Microsoft.Update.Installer.IsBusy`, or an
   UpdateAgentLCU client open in CBS (a fresh install has no TiWorker older than 2
   minutes; but see the `wu` field notes, `docs/roles/management/notes/wu.md`, *Failed
   rounds tried again*: `servicing_wait` held ~11 min while another WUA client
   installed). Check that the COM call works from a network logon (WUA refuses
   downloads to one, see `wim` `act_repair.yaml`).
3. **A deep cleanup in progress**: a CBS session of client CbsTask or Arbiter with
   `Maint: Deepclean` or `Scavenge: Begin` and no `Scavenge: Completed` after it; busy,
   even with a young TiWorker. Name the CBS client in the reason.

Test on a VM: `wim-scan`, then `servicing_state`: `pending_check` at the scan's time;
empty after a reboot whose automatic repair ended (1014). Item 3: start
`\Microsoft\Windows\Servicing\StartComponentCleanup` by hand, read during and after.

## `wim-history`: what Windows did to the store, and when

**Priority:** P2 — "was it our run?" took five ad-hoc runs (one over 20 minutes), and
on two PCs the hour needed was already in `.cab` archives  
**Status:** proposed 2026-12-10; no such action (checked 2026-12-16)

A read-only action (or a field of `wim-scan` when not Healthy) summarising, from a
date on, CBS.log, `CbsPersist_*.log` (`.cab` ones expanded to a temporary folder) and
the Setup log:

1. CBS sessions by client and time: Arbiter, CbsTask, UpdateAgentLCU,
   WindowsUpdateAgent, DISM, AutomaticCorruptionRepairTool;
2. deep cleanups: `Maint: Deepclean` with the packages removed (`Trying to
   prune/uninstall package …`, `packages pruned/removed`), `Scavenge: Begin/Completed`;
3. for each component `wim-scan` reports damaged: the first log line naming it after
   the last Healthy scan, and the last write time of its WinSxS folder;
4. reboots (1074 with the requesting process, 6005/6006) and Setup 1/2/4 and
   1013/1014/1015 in the same span.

One line per event, capped (~200) so 30 hosts stay readable. One parser in
`pkg_utils/files/`, shared with the `wu` report below.

Test: on a VM, `StartComponentCleanup` by hand and a reboot, then `wim-history` from
before: session, cleanup and reboot in order; again after the logs rotated into a
`.cab`.

## `wu-run`: report what Windows did during the run

**Priority:** P2 — 0x80240016 on 8 PCs while on 6 of them Windows was removing
packages from the store; the run was blamed first  
**Status:** proposed 2026-12-10, after `wim-history` (same parser); narrowed 2026-12-16

Already there (v0.30.0, `846c74f`, `7ae280f`): when a round fails because Windows was
installing on its own (0x80240035, 0x80240016), the report says so on its "Tried
again" line, and updates Windows installed meanwhile are marked as not offered again.
The field notes (`docs/roles/management/notes/wu.md`, *Failed rounds tried again*) read
the 8-PC 0x80240016 case as an UpdateAgentLCU install; the priority above reads the
same PCs as package removal on 6: both happened, keep them side by side.

Missing: in `win_workman_wu_report` (`roles/wu/tasks/run_report.yaml`), for the span of
the run, whether a round failed or not: installs started by Windows (UpdateAgentLCU,
Setup 1/2/4 with the KB); deep cleanups and the packages removed; a line
`windows_servicing_during_run: [...]` and, after a deep cleanup, the warning "Windows
removed packages from the store during the run: run wim-scan".

Test: on a VM with the pause expired and a new cumulative, start `wu-run` while Windows
installs on its own; the report lists the UpdateAgentLCU install.

## Reboots from outside Ansible during servicing (Veyon)

**Priority:** P3 — documentation  
**Status:** proposed 2026-12-10; not in `docs/roles/catalog/veyon.md` (checked
2026-12-16)

A teacher restarted a class twice from the Veyon console (1074 by `veyon-server.exe`)
6–11 minutes into the automatic maintenance's deep cleanup. Not the cause of the
damage, but the same situation as a `restart` held by servicing (handled by the role
since v0.18.0), outside the runs. In `docs/roles/catalog/veyon.md`: a restart or
shutdown from Veyon does not check Windows servicing. Look whether Veyon can replace
its built-in restart with a custom command that reads `servicing_state` first; if not,
a note for teachers.
