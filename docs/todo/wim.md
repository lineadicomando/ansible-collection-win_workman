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

## `wim-repair`: wait for idle servicing, and a time limit

**Priority:** P1 — a repair competing with Windows servicing fixed 104 files out of 790
and needed TiWorker killed by hand  
**Status:** proposed 2026-12-10 at `9ba60c7` (v0.16.0), code read

The case: `wim-repair` started at the minute Windows started an automatic repair (stuck
over an hour downloading from Windows Update at 25 %) and a cumulative install
(UpdateAgentLCU). The repair worked on a store that was still changing; finishing took
killing DismHost and TiWorker and a reboot. The day after, 9 repairs out of 9 went
through because servicing was checked by hand first (a few seconds on 8 PCs).

What the code does (`roles/wim/tasks/act_repair.yaml`): `pending_restart` first (only
the reboot flags, not TiWorker), then ScanHealth and RestoreHealth in one
`win_powershell` as SYSTEM, **with no `async` and no time limit**.

This revisits the choice "DISM and sfc diagnose rather than gate"
(`pkg_utils/tasks/servicing_state.yaml`, `servicing_wait.yaml`) **for the repair only**:
queueing is harmless for a scan, which changes nothing, but a repair queued behind an
automatic repair waits without bound and then works on a store being modified; a deep
cleanup in progress is servicing as well.

What to change:

1. Before RestoreHealth, and before the restart of a pending reboot (it would become a
   shutdown held by servicing, see [restart](restart.md)), include
   `pkg_utils/servicing_wait`; still busy at the deadline: fail the host with the
   reasons and `since`, e.g. `Component servicing busy since 09:16: automatic repair
   (1013), TiWorker. Repair not started.` A variable `win_workman_wim_repair_servicing_wait`
   (true) keeps the old behaviour reachable.
2. RestoreHealth bounded like scan and check: `async` with
   `win_workman_wim_repair_timeout` (proposed 3600; 0 = no limit), on timeout the
   `servicing_state` message of `outcome.yaml` ("DISM keeps running on the host until
   it ends"). **Check first that `async` works with `become_user: SYSTEM` (runas)** on
   `win_powershell`; if it does not, split ScanHealth (async, as the connecting user)
   from RestoreHealth or run RestoreHealth through `pkg_utils/run_as_system`.
3. `pkg_utils/servicing_wait.yaml`: reword the header (it is for actions Windows refuses
   *or that must not run on a changing store*).

Test on a VM: `DISM /Online /Cleanup-Image /ScanHealth` started by hand, then
`wim-repair`: it waits, logs "dism running", starts afterwards. With
`win_workman_servicing_wait_timeout=120` and a long session: fails in time with the
reason. Healthy idle host: no change in behaviour or duration.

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
