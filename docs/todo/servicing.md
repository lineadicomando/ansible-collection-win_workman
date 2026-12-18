# Reading what Windows servicing does

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md). The cases are
those of [wim](wim.md#context): read that context first.

## `wim-history`: the components a scan found damaged

**Priority:** P3 — the rest of `wim-history` is done (v0.32.0)  
**Status:** 2026-12-18: `wim-history` reads sessions, deep cleanups with their packages
by build, scavenges, package sessions, startup processing, reboots and Setup events
(`pkg_utils/files/cbs_history.ps1`); this part left out

For each component `wim-scan` reports damaged: the first log line naming it after the
last Healthy scan, and the last write time of its WinSxS folder. Needs the component
names from `scan` (the `CSI Payload Corrupt` lines) passed in, and a host with a
Repairable store to test on.

Log formats, read on a VM (2026-12-16 and 2026-12-18, 26200.10251), what
`servicing_state.ps1` and `cbs_history.ps1` rely on:
- columns are padded (`Maint: processing started.  Client: CbsTask, Session: …`, two
  spaces): match with `\s+`;
- a maintenance pass: `Maint: processing started. Client: <C>, Session: <S>` …
  `Maint: begin|end <step>` (deep clean, drain catalogs, archive logs, scavenge) …
  `Maint: Deepclean: Trying to prune|uninstall package <P>` (a package may be both),
  then `packages pruned: <n>`, `packages removed: <n>` … `Maint: completed, …
  used space change: <n> KiB` (bytes freed wrap as an unsigned 64-bit number before
  the division: just under 2^54) … `Maint: processing complete. Session: <S>.`;
  each package it removes is an `Exec: Processing started` session of the same client;
- an install: `Exec: Processing started. Client: <C>, Session: <S>, Package: <P>` until
  `Exec: Processing complete. Session: <S>, Package: <P>` or `Session: <S> finalized`;
- `CbsPersist_*.cab` holds a file named `.cab` that is either another cabinet or the
  plain log (both seen): test the `MSCF` signature; rotated `CbsPersist_*.log` also
  exist uncompressed;
- the Setup log writes a 1/2 pair per package the deep cleanup removes (client
  `CbsTask`): hundreds of lines;
- registry: `SideBySide\LastSuccessfullScavenge` (FILETIME), CBS
  `LastDeferrableMaintenanceTime`.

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
