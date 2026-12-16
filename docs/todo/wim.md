# `wim`: repairs beside Windows servicing

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md).

## Context

From a Fleet operator report of 2026-12-10 (30 Windows 11 26H2 laptops, build
26300.10248; [full
report](archive.md#fleet-report-of-2026-12-10-servicing-and-the-component-store)):

- **The automatic repair at boot**: AutomaticCorruptionRepairTool (Setup 1013,
  "Automatically Triggered: 1") held DISM for 78 minutes. The report blamed
  ScanHealth for it through `NonStart: Set pending store consistency check`, but on a
  VM (2026-12-16) CBS writes that line at most TiWorker starts, scan or not, and a
  Healthy scan was followed by no automatic repair: more likely the corruption the
  scans found arms it (CBS `Corrupt`, `AutoRepairNeeded`, read by `servicing_state`
  as `repair_pending` since v0.31.0; not yet seen set).
- **Windows' deep cleanup damages the store**: `Maint: Deepclean` (client Arbiter or
  CbsTask) removed the 24H2 checkpoint `Package_for_RollupFix…26100.1742.1.10`
  (KB5043080) and the `Scavenge` deleted files still referenced: 9 healthy PCs became
  Repairable, 2–6 files missing, all of 24H2 base versions (26100.1455–1742). Not
  caused by `wu-run`.
- **Repaired by the 26100.1742 image alone** on 9 out of 9; Windows Update does not
  serve those base payloads, so a repair without a source cannot fix them.

## Open question: does the deep cleanup delete the repaired files again?

**Status:** waiting for the Fleet operator (due from about 2026-12-17)

`wim-scan` now names the versions of the damaged components and suggests the source
(done 2026-12-16; docs: the `wim` section of `system-tools.md`). Still open: read
`wim-scan` on the PCs repaired with the 26100.1742 image after a CbsTask session with
`Maint: Deepclean`. If the files go again, `wim-history` in
[servicing](servicing.md) becomes P1. On a Repairable PC, read `pkg_utils`
`servicing_state` too: whether `repair_pending` shows `Corrupt` or `AutoRepairNeeded`,
and whether the next boot then runs the automatic repair (Setup 1013/1014).

On a 25H2 VM (26200.10251, 2026-12-16) a deep cleanup started by hand
(`StartComponentCleanup`) removed 73 packages, `Package_for_RollupFix…26100.1742.1.10`
among them, and the scan after it was Healthy: the removal alone does not damage the
store; what the lab PCs had more is not known.
