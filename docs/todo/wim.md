# `wim`: repairs beside Windows servicing

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md).

## Context

From a Fleet operator report of 2026-12-10 (30 Windows 11 26H2 laptops, build
26300.10248; [full
report](archive.md#fleet-report-of-2026-12-10-servicing-and-the-component-store)):

- **ScanHealth arms the automatic repair**: it leaves `NonStart: Set pending store
  consistency check` in CBS.log, and the next boot runs AutomaticCorruptionRepairTool
  (Setup 1013, "Automatically Triggered: 1"), which held DISM for 78 minutes.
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
[servicing](servicing.md) becomes P1.
