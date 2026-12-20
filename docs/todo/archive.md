# Backlog archive

Evidence and investigation logs behind open entries, kept for reference; not needed
to act on them. Indexed from [`TODO.md`](../../TODO.md) and linked from the entries.

## Fleet report of 2026-12-10: servicing and the component store

Behind [servicing](servicing.md). A lab of 30 Windows 11 26H2
laptops on Wi-Fi (build 26300.10248), 2026-12-02 to 2026-12-10, after the Windows
Update pause expired. The PCs stay off for days, then all start together and the runs
begin minutes later, while Windows services the store on its own (automatic updates,
the automatic repair at boot, the deep cleanup, the second reboot after a cumulative).

- **Automatic repair at boot.** CBS logs `NonStart: Set pending store consistency
  check`; at the next boot AutomaticCorruptionRepairTool starts (Setup 1013,
  "Automatically Triggered: 1"). It held DISM for 78 minutes on several PCs (the case
  behind v0.13.0). A plain ScanHealth leaves the same mark: after a `wim-scan` the line
  was on all 11 PCs read, healthy ones included. After a successful repair, the next
  boot started no automatic repair (9 out of 9). *Read again on a VM, 2026-12-16:*
  CBS writes that line at most TiWorker starts, scan or not, so it is no sign of a
  repair to come (see [servicing](servicing.md#context)).
- **Deep cleanup.** `Maint: Deepclean` removed packages Windows deems superseded, among
  them `Package_for_RollupFix~31bf3856ad364e35~amd64~~26100.1742.1.10` (KB5043080, the
  24H2 checkpoint cumulative) and the Core and Professional editions at 1742; the
  `Scavenge` that follows deleted their files, some still referenced by installed
  packages, which ScanHealth reports as Repairable. 9 PCs out of 30, healthy the day
  before, had 2–6 files missing in 1–3 components, all of 24H2 base versions
  (controlcenter 26100.1591, host-network-service 26100.1742, a `.cip` at 26100.1455).
  The cleanup ran from client Arbiter (Windows preparing the update; same minute on
  five PCs) or CbsTask (automatic maintenance, "6 days since scavenge", hours after the
  runs). Not `wu-run`: no competition in the CbsTask group, PCs that had the
  competition are healthy, its installs were refused, and before installing it only
  reads the registry. What started Arbiter on several PCs within a minute is not
  explained.
- **Repair.** The 26100.1742 image alone: 9 out of 9 `RestoreHealth succeeded`, Healthy
  right after and after a reboot. On 2026-12-05 the 1742 alone on a PC that also missed
  recent files left inconsistent attributes, reported again after the automatic repair.
- **Microsoft context.** In June 2026 (WI1317180) Microsoft gave as a workaround for
  0x800f0993 and 0x80073712 on PCs upgraded to 24H2/25H2 the removal of that same
  package; Microsoft Q&A has reports of deleted KB5043080 base payloads (0x80070306) and
  of 0x800f0993 on 26H2 for a missing base file. Expect more cases.
- **Veyon.** A teacher restarted a class twice from the Veyon console (1074 by
  `veyon-server.exe` for SYSTEM) 6–11 minutes into a deep cleanup; a host whose cleanup
  ran undisturbed was damaged too.

## Repaired stores and the deep cleanup (2026-12-17)

Follow-up of the report above, answered by the Fleet operator on 2026-12-17; moved here
from the backlog on 2026-12-19 (3 PCs still to read, tracked by the operator).

On 15 PCs repaired with the 26100.1742 image (build 26300.10253), read 5–8 days later:
12 had at least one full CbsTask `Maint: Deepclean` with `Scavenge: Completed` after
the repair (10–94 packages pruned each; two of them one hour after the repair, pruning
as many packages as the cleanup that had damaged them), the 9 of the first report
among them. All 15 `wim-scan` Healthy, 0 corruptions; `Corrupt` and
`AutoRepairNeeded` 0; no Setup 1013 "Automatically Triggered: 1" after the repair (the
automatic repairs at boot were all before it). Hence `wim-history` (v0.32.0; one part
left in [servicing](servicing.md)).

Not known: which packages those cleanups pruned (only counted), so whether the
26100.1742 ones were among them. The 3 PCs with no deep cleanup since the repair: read
`wim-scan` after their next one; reopen in the backlog only if one turns Repairable.

On a 25H2 VM (26200.10251, 2026-12-16) a deep cleanup started by hand
(`StartComponentCleanup`) removed 73 packages, `Package_for_RollupFix…26100.1742.1.10`
among them, and the scan after it was Healthy: the removal alone does not damage the
store; what the lab PCs had more is not known.

## `wim-repair` from a folder (2026-11-05)

Behind the `wim-repair` source entry in [management](management.md). On a production
host a repair from a `wim:` image of the base build fixed all but three payloads,
belonging to component versions installed by later cumulatives. The source was a folder
`<dir>\Windows\WinSxS\` holding only those three component directories, copied from a
healthy host with the same versions, plus their three `.manifest` files under
`WinSxS\Manifests\`; `win_workman_wim_repair_source: '<dir>\Windows'`. `RestoreHealth`
succeeded and the next `scan` was Healthy. Not tested: whether the manifests are
needed, and pointing the source at `WinSxS` instead of `Windows`.

## `file_copy-pull` incident (2026-11-05)

Behind [file-copy-pull](file-copy-pull.md). Three directories of ~550–575 files each
plus three single files (1702 files, 36 MB), without `archive`, through `run_tasks`.
1662 files arrived; the 40 missing were consecutive items of `Fetch the files`, while
the host stopped answering (SSH "connection refused", then "timed out", then "no route
to host"; the outage was outside the role) and came back for the rest. The play ended
`unreachable=1`, `failed=0`, loop `"All items completed"`; *Report what was pulled*
never ran, and the missing files were found only by comparing the result with the tree
on the controller. Each per-item result was ~230 KB on a 575-file directory (the whole
target with its `Files` list in `item.0`), ~380 MB of log in all; the MCP client lost
the connection (`Connection closed`) while the run finished and wrote its `.done`.

## Code defects fixed

From the code-defects entry (found 2026-11-28 by the documentation audit, all fixed by
v0.46.4, 2026-12-20):
`services[]` entries without `start_mode` and `state` (started again, start mode kept; on a test VM, 2026-12-20); `brave` `kill_processes` (off with Brave running, on a test VM, 2026-12-20); `googledrive` `desktop_shortcut: false` through `shortcuts_create` (on a test VM, 2026-12-20); stale text: `python313` deprecation warning, `ntop` header, `meta/main.yaml` of `winrar`, `putty`, `winscp`, `notepadpp`, `powertoys` aligned (GPL, `pkg_utils` dependency, `allow_duplicates: false`; `info` and `putty` on/off run on a test VM, 2026-12-20); `winfsp` installs `virtiogt` and `VirtioFsSvc` only on a VirtIO guest (v0.46.0, tested on a test VM 2026-12-20); `googledrive` `AutoStartOnLogin` (the uninstaller deletes the key: `off` was fine; `on` with `auto_start: false` now removes the value, tested on a test VM 2026-12-20); `shortcuts` entries without `icon`, `directory` or `description` (created and removed on a test VM, `tinycad` unchanged, 2026-12-20); an AppX match refused by `off` before `win_package` (forced `provider: appx` on a test VM, 2026-12-20); `laragon` `searchName` without the version (older releases found, upgraded and removed; tested 2026-12-20); `opera-off` reporting success with Opera still installed (`off` fails when the package
is still detected, `8c917e1`; not run on opera); the `autologon` manifest default
(`683c2e6`); googledrive `defaults/maint.yaml`, python310 "imminent" warning
(`e65b809`); `edge-on-32bit` paths (`b8b1883`); seb killing `seb` (`kill_processes`,
`d65b46c`); `display_scale-set-100` (`Win8DpiScaling=1`, tested on a VM recommending
125 %, 2026-12-16); `vcredist14-off` removing 2012/2013 (`version_like: "14.*"`, tested
on a VM with only 2013 x64); the detected language overriding
`win_workman_default_lang` (`detect_lang` writes `win_workman_detected_lang`);
`seb-config_key` (SEB-JSON hash, checked against the Moodle `quizaccess_seb` test
vectors). v0.43.0 (2026-12-19): `nircmd` never upgrading (sha256 pinned), the
manifest and comment batch of the 2026-12-15 audit, the stale "Unlike logoff" comment.
The `autocadlt2026-off` language pin moved to [autocad](autocad.md).

