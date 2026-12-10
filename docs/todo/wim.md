# `wim`: repairs beside Windows servicing, and which source repairs what

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md).

**Source:** a report of the Fleet operator of 2026-12-10, from a lab of 30 Windows 11
26H2 laptops on Wi-Fi (build 26300.10248) between 2026-12-02 and 2026-12-10, after the
Windows Update pause had expired. The PCs stay off for days, then all start together
and the runs begin minutes later, while Windows services the component store on its
own: automatic updates, the automatic repair at boot, the deep cleanup of superseded
packages, the second reboot after a cumulative.

## Context: what Windows did on its own

- **Automatic repair at boot.** CBS logs `NonStart: Set pending store consistency
  check`; at the next boot Windows starts AutomaticCorruptionRepairTool (Setup event
  1013 with "Automatically Triggered: 1"). That repair held DISM for 78 minutes on
  several PCs (the case behind v0.13.0). **A plain ScanHealth leaves the same mark**:
  after a `wim-scan` the line appeared on all 11 PCs read, healthy ones included. After
  a successful repair, the next boot started no automatic repair (9 PCs out of 9).
- **Deep cleanup.** `Maint: Deepclean` removes packages Windows deems superseded, among
  them `Package_for_RollupFix~31bf3856ad364e35~amd64~~26100.1742.1.10` (KB5043080, the
  24H2 checkpoint cumulative) and the Core and Professional editions at 1742; the
  `Scavenge` that follows deletes their component files. Some of those components are
  still needed by installed packages: references without files, which ScanHealth reports
  as Repairable. 9 PCs out of 30, all healthy the day before, never repaired, had 2–6
  files missing in 1–3 components, all of 24H2 base versions (controlcenter
  26100.1591, host-network-service 26100.1742, a `.cip` at 26100.1455). The cleanup ran
  from client Arbiter (Windows preparing the update; session at the same minute on
  five PCs) or CbsTask (automatic maintenance, "6 days since scavenge", hours after the
  runs ended). `wu-run` is not the cause: no competition in the CbsTask group, PCs that
  had the competition are healthy, its installs were refused, and before installing the
  role only reads the registry. What started Arbiter on several PCs within a minute is
  not explained.
- Repaired with the 26100.1742 image alone: 9 out of 9 `RestoreHealth succeeded`,
  Healthy right after and after a reboot.
- Microsoft context: in June 2026 (WI1317180) Microsoft gave as a workaround for
  0x800f0993 and 0x80073712 on PCs upgraded to 24H2/25H2 the removal of that same
  `Package_for_RollupFix…26100.1742.1.10`; Microsoft Q&A has reports of deleted KB5043080
  base payloads (0x80070306) and of 0x800f0993 on 26H2 for a missing base file. Windows
  Update does not serve the 1742 base payloads: a repair without a source cannot fix
  these. Expect more cases.

## `wim-scan`, `wim-repair`: the versions of the damaged components, and the source that fits

**Priority:** P2 — three times out of three the right source was not the host's build;
finding out took ad-hoc reads of CBS.log, which rotates meanwhile  
**Status:** proposed 2026-12-10 at `9ba60c7` (v0.16.0)

`act_scan.yaml` already matches `CSI Payload Corrupt (x) <component>\<file>` and keeps
only the count of components; the component name carries its version
(`amd64_…_31bf3856ad364e35_10.0.26100.1591_none_…`).

What to change:

1. In the result of scan (and check): `Versions` (version → number of files) and the
   host build; in the message, e.g. `… 2 files of components older than the build
   (26100.1742, 26100.1455): an image of the host's build will not repair them.`
2. `OlderThanBuild: true` when a damaged component is older than the build.
3. A suggested source: all versions ≤ 26100.1742 (the 24H2 base) →
   `SuggestedSource: 26100.1742`; recent and base versions together → the two steps
   below, in that order. Keep it a hint, not a rule: the role does not know the images
   in the storage.
4. `wim-repair` failing on `Missing replacement payload`: the same list in the
   message, from the `Get-CbsEvidence` lines.

Test on a VM: delete a payload of a base component in WinSxS (take ownership; on a
throw-away snapshot) and of a recent one; the scan must list both versions and flag the
old one.

## `wim`: document which source repairs what

**Priority:** P3 — documentation  
**Status:** proposed 2026-12-10

In `docs/roles/management/system-tools.md` (section `wim`) and `roles/wim/meta/mcp.yaml`:

- DISM repairs a component only from a source of the **same version as the component**,
  which can be older than the build (24H2 base: 26100.1742).
- Two steps when recent and base files are both missing: the host's build first, then
  26100.1742. Never the 1742 alone in that case: on 2026-12-05 it left inconsistent
  attributes, reported again after the automatic repair at boot. With only base files
  missing the 1742 alone is enough (9 out of 9).
- ScanHealth leaves `Set pending store consistency check`: check with `wim-scan`
  **after a reboot**, and after a 1742 repair also after the next automatic maintenance
  (see the open question below).
- Windows Update does not serve the 26100.1742 base payloads.

**Open question:** does the next deep cleanup delete the repaired 1742 files again (the
packages that owned them are gone)? To be read with `wim-scan` on the repaired PCs after
the next CbsTask session with `Maint: Deepclean`, about a week after 2026-12-10. If they
go again, the two entries above and `wim-history` in [servicing](servicing.md) become
P1.

## The copy of the source left on the host

**Priority:** P3 — 4.8–7.2 GB on laptops with little disk  
**Status:** proposed 2026-12-10

A failed repair leaves the copied image in the destination folder (the project's
`maint_wim_repair.yaml` says so); a successful one runs `file_copy-remove`, which removes
the image but leaves the folder, empty, by design (`act_remove.yaml`: an absolute
destination is never removed). The fix belongs to the project playbook (remove the copy
and the folder also after a failure); in the collection, at most an example in the `wim`
docs of a cleanup in an `always`. No change to `file_copy-remove`.
