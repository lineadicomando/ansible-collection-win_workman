# `wim`: repairs beside Windows servicing, and which source repairs what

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

## `wim-scan`, `wim-repair`: the versions of the damaged components, and the source that fits

**Priority:** P2 — three times out of three the right source was not the host's build;
finding out took ad-hoc reads of CBS.log, which rotates meanwhile  
**Status:** not started; re-checked 2026-12-16 at v0.30.0

`roles/wim/tasks/act_scan.yaml` already matches `CSI Payload Corrupt (x)
<component>\<file>` and keeps only the count of components; the component name
carries its version (`amd64_…_31bf3856ad364e35_10.0.26100.1591_none_…`).

What to change:

1. In the result of scan (check does not read CBS.log; adding it there is new parsing):
   `Versions` (version → number of files) and the host build; in the message, e.g. `… 2
   files of components older than the build (26100.1742, 26100.1455): an image of the
   host's build will not repair them.`
2. `OlderThanBuild: true` when a damaged component is older than the build.
3. A suggested source, as a hint (the role does not know the images in the storage):
   all versions ≤ 26100.1742 → `SuggestedSource: 26100.1742`; recent and base together
   → the two steps of the next entry, in that order.
4. `wim-repair` failing on `Missing replacement payload`: the same list in the message,
   from the `Get-CbsEvidence` lines (`act_repair.yaml`).

Test on a VM (throw-away snapshot): delete a payload of a base component in WinSxS
(take ownership) and one of a recent component; the scan lists both versions and flags
the old one.

## `wim`: document which source repairs what

**Priority:** P3 — documentation  
**Status:** partly done: `system-tools.md` and `roles/wim/meta/mcp.yaml` say DISM needs
a copy of the very same version (checked 2026-12-16); the rest is missing

In `docs/roles/management/system-tools.md` (section `wim`) and
`roles/wim/meta/mcp.yaml`:

- The same version can be **older than the build** (24H2 base: 26100.1742). Qualify
  the paragraph that offers `StartComponentCleanup` as the remedy for a damaged
  component older than the build: a base-version component still referenced by
  installed packages is not removed by it, and the 1742 image repairs it.
- Two steps when recent and base files are both missing: the host's build, then
  26100.1742. Never the 1742 alone in that case (on 2026-12-05 it left inconsistent
  attributes, reported again after the automatic repair). Base files only: 1742 alone.
- ScanHealth arms the automatic repair: run `wim-scan` **after a reboot**, and after a
  1742 repair again after the next automatic maintenance.
- Windows Update does not serve the 26100.1742 base payloads.

**Open question:** does the next deep cleanup delete the repaired 1742 files again?
Read `wim-scan` on the repaired PCs after a CbsTask session with `Maint: Deepclean`
(due from about 2026-12-17; ask the Fleet operator). If they go again, the entry above
and `wim-history` in [servicing](servicing.md) become P1.

## The copy of the source left on the host

**Priority:** P3 — 4.8–7.2 GB on laptops with little disk  
**Status:** still open in the project playbook (checked 2026-12-16)

A failed repair leaves the copied image in `wim_repair` under the remote temporary
directory (`C:\Windows\Temp\ansible\wim_repair`, admin-only since the project's
`ff1f1f4`: a disk-space issue, no longer a security one; the project's
`playbooks/maint_wim_repair.yaml` says so; a later run removes it, and an old
`C:\win_workman_repair` from earlier versions must be deleted by hand); a successful one
runs `file_copy-remove`, which leaves the folder empty by design (`act_remove.yaml`
never removes an absolute destination). Fix in the project playbook: remove the copy
and the folder after a failure too (an `always`). In the collection, at most an example
of that cleanup in the `wim` docs; no change to `file_copy-remove`.
