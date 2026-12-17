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

## Answered: the deep cleanup did not delete the repaired files again

**Status:** answered by the Fleet operator on 2026-12-17; 3 PCs still to read

On 15 PCs repaired with the 26100.1742 image (build 26300.10253), read 5–8 days later:
12 had at least one full CbsTask `Maint: Deepclean` with `Scavenge: Completed` after
the repair (10–94 packages pruned each; two of them one hour after the repair, pruning
as many packages as the cleanup that had damaged them), the 9 of the first report
among them. All 15 `wim-scan` Healthy, 0 corruptions; `Corrupt` and
`AutoRepairNeeded` 0; no Setup 1013 "Automatically Triggered: 1" after the repair (the
automatic repairs at boot were all before it). So `wim-history` stays P2.

Not known: which packages those cleanups pruned (only counted), so whether the
26100.1742 ones were among them. The 3 PCs with no deep cleanup since the repair: read
`wim-scan` after their next one; reopen this entry only if one turns Repairable.

On a 25H2 VM (26200.10251, 2026-12-16) a deep cleanup started by hand
(`StartComponentCleanup`) removed 73 packages, `Package_for_RollupFix…26100.1742.1.10`
among them, and the scan after it was Healthy: the removal alone does not damage the
store; what the lab PCs had more is not known.
