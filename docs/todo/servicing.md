# Reading what Windows servicing does

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md). The cases are
those of [wim](wim.md#context): read that context first.

## `wim-history`: what Windows did to the store, and when

**Priority:** P2 — "was it our run?" took five ad-hoc runs (one over 20 minutes), and
on two PCs the hour needed was already in `.cab` archives  
**Status:** proposed 2026-12-10; no such action (checked 2026-12-16); stays P2: the
repaired files survived the next deep cleanups ([wim](wim.md), 2026-12-17)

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

Read on a VM (2026-12-16, 26200.10251), what `servicing_state.ps1` now relies on:
- columns are padded (`Maint: processing started.  Client: CbsTask, Session: …`, two
  spaces): match with `\s+`;
- a maintenance pass: `Maint: processing started. Client: <C>, Session: <S>` …
  `Maint: begin|end <step>` (deep clean, drain catalogs, archive logs, scavenge) …
  `Maint: Deepclean: Trying to uninstall package <P>`, then `packages pruned: <n>`,
  `packages removed: <n>` … `Maint: processing complete. Session: <S>.`; each package
  it removes is an `Exec: Processing started` session of the same client, not all
  closed one by one;
- an install: `Exec: Processing started. Client: <C>, Session: <S>, Package: <P>` until
  `Exec: Processing complete. Session: <S>, Package: <P>` or `Session: <S> finalized`;
- a deep cleanup wrote 30 MB in 2 minutes, a cumulative 200 MB: read backwards, and
  `CbsPersist_*.cab` holds another `.cab` (expand twice); in the field
  (2026-12-17) that inner one was already plain text, and rotated `CbsPersist_*.log`
  also exist uncompressed: read all three forms. The pass also archives the
  older logs into `.cab` (`Maint: begin archive logs`);
- registry: `SideBySide\LastSuccessfullScavenge` (FILETIME), CBS
  `LastDeferrableMaintenanceTime`.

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
