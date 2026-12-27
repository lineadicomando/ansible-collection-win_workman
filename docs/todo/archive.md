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

Closed 2026-12-27. `run_tasks` returned the whole output in one result, which is how
380 MB reached the client: a tool result is now capped
([mcp.md](../mcp.md#size-of-a-result)). Measured with one small item per file: about
90 bytes a file fetched (2000 files, 175 KB), and with the host unreachable a final loop
result on one line, about 240 bytes a file. The path where a file is still missing after
the second try ran on a test VM (a file with read denied): listed, host failed.

## Code defects fixed

From the code-defects entry (found 2026-11-28 by the documentation audit, closed
2026-12-20). Fixed 2026-12-20, each tested on a test VM (commit messages say how):
`laragon` `searchName` without the version (v0.44.1); `off` refusing an AppX match
before `win_package` (v0.44.2); `shortcuts` without `icon`, `directory`,
`description` (v0.44.3); `googledrive-on` with `auto_start: false` removing
`AutoStartOnLogin`, `off` was already clean (v0.45.0); `winfsp` guest tools only on a
VirtIO guest (v0.46.0); `python313` warning, `ntop` header, meta of `winrar`, `putty`,
`winscp`, `notepadpp`, `powertoys` (v0.46.1); `googledrive` `desktop_shortcut: false`
through `shortcuts_create` (v0.46.2); `brave` `kill_processes` (v0.46.3);
`services[]` defaults (v0.46.4). Earlier: `opera-off` reporting success with Opera still installed (`off` fails when the package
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

## Code review of 2026-12-15

found 2026-12-15 by a full read of v0.22.4 (`e010c97`), split by area.
Fixed the same day and removed: `usr`/`remote_tmp` ACL owner, MCP extra vars
templated, empty action, `zoom`/`blender` pinned ProductCode, `C:\PortableApps`
writable by users (found while fixing; also `C:\Autodesk` and the `win_iso` DISM
folder, and the project's `maint_wim_repair.yaml` copy moved under the remote tmp),
`openssh-harden` lock-out (rollback armed before the restart, tested), `autologon` default account (none now; administrators refused), `$proc.ExitCode` (checked on a test VM: `$null` only with `-NoNewWindow`, which none of the flagged calls uses; `$null = $proc.Handle` added anyway), `off` never verifying (fails now when detection still finds the package after a 60 s settle), `filezilla` matching FileZilla Server (`FileZilla [0-9]*`, the client's entry checked on a test VM), `privacy-off` deleting whole policy keys, `shutdown` 1190, `wu` retry of a whole-call
failure, reboots for `PendingFileRenameOperations` alone, WinRM (support dropped in v0.25.0), hives left loaded and `usr-info` `reg.exe` under `Stop` (shared `pkg_utils/files/hive.ps1`, tested with a stale and a held hive), `run_as_system` echoing the AutoCAD product key, the MCP servers (inventory and playbook names checked, `latest` set at the start, a run whose runner died reads as ended, errors marked `isError`), portable programs run by a standard user (`postman`, `tinycad`, `ntop`, `nircmd` on a read-only `C:\PortableApps`, as a domain student), `usr-off` keeping the policy's version, `usr-apply` with a group, a string of agent arguments (`tests/usr_zed.yaml` of the project), `kill_processes` of `postman`, `tinycad`, `ntop`, `nircmd` and `kill` waiting for the processes to exit (`off` with each app open). 2026-12-16: `gimp` pin dropped, `kill_paths` for `gimp` and `laragon`, `p7zip` architectures kept apart, `winrar` found when installed by hand, `nodep` on every dependency guard (all tested on a test VM); second batch: `bundle_parts_off` waits for Windows Installer and retries 1601/1618, `wu-sync_ui` result in `win_workman_wu_sync_ui_result`, `file_copy` `.` segments and same-name profiles in `pull` (`name.DOMAIN`), `galene` master per lab and tokens only for its own clients, Veyon `config` (cleanup in `always`, no controller temp file, previous key restored on a failed import, `veyon-cli` exit code ignored: 4.11.5 crashes on exit), `win_iso` user name XML-escaped and `wipe_disk` documented as UEFI only. `sketchup2026` pin kept: the pinned key is the InstallShield `SuiteId`, read from the Setup.xml of the 26.1 and 26.2 setups (the same; the inner MSI codes change). AutoCAD `act_off`: ODIS paths quoted (2023, 2026), the 2026 locale taken from the bundle manifests on disk, 3010 accepted and a verify step added to 2026 (as 2023 had) (lint and the locale expression checked; no host with AutoCAD, see [autocad](autocad.md)). `secure_dir` of `win_iso` exercised (an `ssh=dism` build on a test VM: `C:\win_iso` owned by Administrators, protected, SYSTEM and Administrators only, removed at the end); the mount folder takes the ACL of the image root while mounted: the docs ask for a DISM host nobody uses, in `lock` mode; that of `autocadlt2026` waits with [autocad](autocad.md). Not exercised on a host: the 1618 retry, `pull` with two same-name profiles, the restore of the previous Veyon key. Nothing here repeats the code-defects entry ([above](#code-defects-fixed)) or the other entries. Items marked
✔ were re-checked in the code (all items again on 2026-12-16 at v0.30.0, line numbers updated); the others were read once and not reproduced on a host.

Small faults, closed 2026-12-27 (v0.47.2). Tested on a test VM: `shutdown-on` with a
delay of 0 (now at least 3 s), `autoshutdown` message over 511 characters refused (the
real limit, not the documented 512), `wim-repair` waiting for the ISO's drive letter and
leaving an ISO it did not mount (those functions alone, on a small ISO), the `win_iso`
working folder left on the DISM host reported (its script alone, with a held file),
`win_clean_temp` reports, `start_process` without arguments, `/SUPPRESSMSGBOXES` for
`git` and `vscode`, the `mysql_workbench` icon and the bytecode its `off` left. On throwaway repositories: `release.sh`
with a push refused and a pin repository behind, ahead or unreachable. By checksum: the
archive URLs of `libreoffice` and `mysql_*`, the SHA-256 of `embarcadero_devcpp`.
Documented: `wu-run` without restart, Entra ID profiles (`S-1-12-1-*`) not seen by
per-profile roles, `newBrowserWindowByLinkPolicy` effective on Windows. Left as they
are: `ms_account-off` removes the values (the Windows default; the manifest says so),
`logDirectoryWin` of `seb` keeps its doubled backslashes (another text changes the
Config Key), `winfsp` starts `VirtioFsSvc` on VirtIO guests only since v0.46.0.
