# System tool roles

Small management roles with few or no variables: `oobe`, `widgets`, `wim`,
`ms_account`, `chkdsk`, `sfc`, `logoff`, `shutdown`, `ping`, `wol`. `restart` has its
own page ([restart](restart.md)).

## oobe

Toggles the OOBE privacy and first-logon screens through `HKLM` values: the
`DisablePrivacyExperience` policy (`Policies\Microsoft\Windows\OOBE`) and, under
`CurrentVersion\OOBE`, `DisablePrivacyExperience`, `PrivacyConsentStatus`,
`CompletedPrivacyConsent`, `DisableVoice`, `SkipPrivacySettings`, `SkipMachineOOBE`,
`SkipUserOOBE` (1). Releases before 0.19.3 also wrote `SystemSetupInProgress` (0) under
`CurrentVersion\OOBE`, where Windows does not read it (its value lives in
`HKLM\SYSTEM\Setup`): both actions now remove it.

| Action | Does |
|---|---|
| `on` *(default)* | remove those values: Windows shows the OOBE screens again |
| `off` | write them: the screens are skipped |

## widgets

Sets the `AllowNewsAndInterests` policy (`HKLM\SOFTWARE\Policies\Microsoft\Dsh`) after
logging off every user session (`pkg_utils` `logoff`), so the change applies at once.
The logoff happens on every run, even when the policy already has the value.

| Action | Does |
|---|---|
| `on` *(default)* | log off, policy `1`: Widgets allowed |
| `off` | log off, policy `0`: Widgets disabled |

## wim

Component store health of the running Windows (`Repair-WindowsImage -Online`, the
DISM cmdlets).

| Action | Does |
|---|---|
| `check` *(default)* | `CheckHealth`: reads the flag left by the last scan or repair, so it can be stale either way |
| `scan` | `ScanHealth`, the real check; reports the state with the corruption counted in the summary written to `CBS.log` (total, payload files, components) and the versions of the damaged components, with the source that may repair them |
| `repair` | `ScanHealth`, then `RestoreHealth` only on a `Repairable` store; fails unless it reaches `Healthy` |
| `history` | reads only: what Windows servicing did to the store since a date, one line per event, the packages each deep cleanup pruned, by build, and where the logs first name each component the last check found damaged |

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_wim_check_fail_on_repairable` | `true` | `check` fails on `Repairable`; `false` only reports |
| `win_workman_wim_scan_fail_on_repairable` | `true` | the same for `scan` |
| `win_workman_wim_timeout` | `2700` | seconds `scan` and `check` may take; past it the host fails, saying what component servicing was doing. `0`: no limit |
| `win_workman_wim_repair_servicing_wait` | `1800` | seconds `repair` waits for Windows to finish servicing the store on its own before it starts (and before its restart); still busy then, the host fails with the reasons and nothing is repaired. `0`: no wait |
| `win_workman_wim_repair_timeout` | `5400` | seconds `repair` may take; past it the host fails, saying what component servicing was doing. `0`: no limit |
| `win_workman_restart` | `true` | `repair` restarts the host first when Windows has a reboot pending (not for `PendingFileRenameOperations` alone); `false` skips it |
| `win_workman_wim_repair_source` | `""` | local source of `repair`; empty: Windows Update |
| `win_workman_wim_repair_edition` | `""` | with an `iso:` source, the edition: index, name (`Windows 11 Pro`) or edition ID (`Professional`); empty: the host's own |
| `win_workman_wim_history_since` | `""` | `history` from this date, host time: `yyyy-MM-dd` or `yyyy-MM-dd HH:mm`; empty: 7 days back |
| `win_workman_wim_history_lines` | `200` | `history` shows at most this many lines, the newest (the deep cleanups always in full) |
| `win_workman_wim_repair_limit_access` | `true` | with a source, `/LimitAccess`: no fallback on Windows Update, so the outcome says whether the source works |

`NonRecoverable` and errors fail whatever the variables say. A failure says the state
and the counts (`Image health: Repairable. Detected corruption: …`), not the "Unknown
error" of a failed module.

- **Timeouts.** A DISM call waits behind any other servicing of the store: on a PC off
  for days, an automatic repair at boot that downloads from Windows Update can hold
  `ScanHealth` back for over an hour. Past its timeout a host fails with what
  `pkg_utils/servicing_state` read (`ScanHealth did not finish within 2700 s. Component
  servicing busy: servicing session (TiWorker) since …`), so one PC does not hold up
  the run. The bound stops the wait, not DISM, which runs on (an ISO source stays
  mounted until it ends): a step after it may find it still at work.
- **`scan`/`check` do not wait before starting**: busy servicing does not always block
  DISM (a scan runs beside an automatic repair that finds nothing), and waiting would
  delay healthy PCs. **`repair` does**, up to `win_workman_wim_repair_servicing_wait`:
  queued behind an automatic repair, an update install or a cleanup, it worked on a
  store still changing (seen: 104 files repaired out of 790), and its restart would be
  held at shutdown by the same session. Still busy: `Component servicing still busy
  after 1800 s: … Repair not started.` Then, with a reboot pending, it restarts
  (`RestoreHealth` cannot run with one).
- **Sources** are host paths (no UNC), checked to exist: `wim:C:\Temp\install.wim:1`
  (or `esd:`, with the index), a Microsoft ISO (`iso:C:\Temp\Win11.iso`) or a folder
  of components (a Windows directory or its WinSxS). An ISO is mounted only when the
  store is `Repairable` and dismounted at the end whatever happens; its
  `sources\install.wim` (or `.esd`) is used at the index of the edition asked (default
  the host's `EditionID`); an unknown edition fails listing those the ISO has. With
  `wim:`/`esd:`/`iso:` the result (`Image`) gives the image used and its build beside
  the host's.
- **Same version only.** DISM repairs a component only from a copy of the very same
  version: an image of the base build lacks what later cumulatives installed;
  [`uup_wim`](uup_wim.md) builds one of the PC's build. The same version can be
  **older than the build**: on 24H2, 25H2 and 26H2 the deep cleanup of Windows
  (`Maint: Deepclean`) removes the checkpoint cumulative 26100.1742 and deletes files
  still referenced, of components at 26100.1455–1742. `StartComponentCleanup` does
  not remove those (installed packages still reference them), Windows Update does not
  serve them, and only the 26100.1742 image repairs them (9 PCs out of 9).
- **Which source.** `scan` names the versions of the damaged components
  (`Versions`: version → files, read from the `CSI Payload Corrupt` lines of the
  scan), flags those older than the build (`OlderThanBuild`, by revision: the three
  releases share it) and suggests a source (`SuggestedSource`), a hint since the
  role does not know the images at hand: `26100.1742` when all are 24H2 base
  versions; `<build>, then 26100.1742` when recent and base files are both damaged,
  two repairs in that order (the 1742 alone left inconsistent attributes on such a
  PC); the host's build when none is older. E.g. `Image health: Repairable. Detected
  corruption: 3 (payload: 3, in 2 components). 3 files of components older than the
  build 26200.7462 (26100.1591, 26100.1742): an image of the host's build may not
  repair them. Suggested source: 26100.1742.` A failed `repair` says the same of the
  files no source had (`Missing`, from the `Missing replacement payload` lines).
- **Scan after a reboot.** A boot after a Repairable scan may run the automatic
  repair (AutomaticCorruptionRepairTool); `NonStart: Set pending store consistency
  check` in CBS.log is no sign of it, CBS writes it at most TiWorker starts. After a
  26100.1742 repair, scan again after the next automatic maintenance, which may run the
  deep cleanup again.
- **`repair` runs as SYSTEM** (become `runas`): the Windows Update Agent refuses
  downloads to a network logon, so from the SSH user, even an administrator, every
  download fails with `0x80070005` and the repair with `0x800f0915`. A failed repair
  reports the HRESULT and, in `Cbs`, the CBS.log lines of the attempt (`download
  results`, `Missing replacement payload`).
- **`history`: was it our run?** After a store turns `Repairable`, it says what touched
  it in the span (`pkg_utils/cbs_history`), from CBS.log, the rotated
  `CbsPersist_*.log` and the archived `CbsPersist_*.cab` (the file inside is another
  cabinet or the log itself, whatever its name), the System and the Setup logs:
  maintenance passes by client (`CbsTask`, `CbsAuto`, `Arbiter`) with the space they
  freed, deep cleanups, scavenges, package sessions of Windows Update
  (`UpdateAgentLCU`) and DISM with their result, the startup processing after a reboot,
  store checks and automatic repairs (Setup 1013-1015), restarts with the process that
  asked (1074). The deep cleanup is one line (`deep cleanup ends: 79 pruned, 73
  removed; distinct packages by build: 26100.1: 3, 26100.1742: 76, 26100.5074: 1`)
  and its packages are listed by build: whether the 26100.1742 ones went again shows
  at a glance. Its per-package Setup events are left out. The result is kept in
  `win_workman_wim_history` (`Lines`, `DeepCleanups`, `Damaged`).
- **`history`: when each damaged component first shows.** When the last store check
  in the span (a `scan`, a `repair`, the automatic repair) left corruption, `history`
  reads the logs again from the last check that found none (or from the date) and
  gives, for each component that check named (at most 20), the first line naming it,
  as its WinSxS directory or as an identity (`Microsoft-Windows-winver, version
  10.0.26100.1, arch amd64`), and the last write of its WinSxS directory (a file
  deleted from it changes that time). A component first named by the check itself
  had no earlier servicing line: look at the time of its directory and at the events
  of the span. E.g. `amd64_microsoft-windows-winver_…_10.0.26100.1_none_… (winver.exe):
  directory written 2026-12-27 19:13:43; first named 2026-12-27 19:13:59: CSI … [SR]
  Cannot repair member file … in the store, file is missing`. In
  `win_workman_wim_history.Damaged` (`Check`, `HealthyScan`, `From`, `Components`:
  `Component`, `Files`, `FirstSeen`, `FirstLine`, `ByScan`, `FolderWritten`). The log
  formats it relies on: [notes/cbs-logs.md](notes/cbs-logs.md).

## ms_account

Blocks or allows Microsoft accounts: `NoConnectedUser=3`
(`HKLM\…\CurrentVersion\Policies\System`: users cannot add or sign in with a Microsoft
account) and `DisableUserAuth=1` (`HKLM\SOFTWARE\Policies\Microsoft\MicrosoftAccount`).

| Action | Does |
|---|---|
| `on` *(default)* | write both values: Microsoft accounts blocked, local accounts only |
| `off` | remove them: Microsoft accounts allowed again |

## chkdsk

Online scan (`chkdsk <X>: /scan`) of `win_workman_chkdsk_volumes` (default `["C"]`), with
the volume in use, and the offline repair it may ask for, scheduled at the next boot.

| Action | Does |
|---|---|
| `on` *(default)* | scan each volume, with no restart and nothing scheduled; findings fixable online (unneeded index links, lost files under temporary folders) are repaired and reported `changed` |
| `fix` | schedule the offline repair at the next boot (`Repair-Volume -SpotFix`) on the volumes that need it: dirty or not `Healthy`, as `on` leaves them. `fix-restart` also restarts and scans again; `fix-force` schedules on a healthy volume too (a full check). The arguments combine in any order |
| `cancel` | remove the check scheduled on each volume from `BootExecute`; a volume still dirty is checked at boot anyway |

The exit code is a `Volume.RepairStatus` value (the enum of `Repair-Volume`, in the
Storage module's `Volume.cdxml`), not only the classic 0–3. The role classifies it and
cross-checks the dirty bit and `HealthStatus`; `Repair-Volume -Scan`, a second full scan,
decides only an unknown code, a scan still needing a retry after the second attempt, or a
volume contradicting a good code (with no verdict, such a volume counts as needing an
offline fix).

| Exit | `RepairStatus` | Result |
|---|---|---|
| 0, 4 | `NoErrorsFound`, `ScanNoErrorsFound` | ok |
| 1, 2, 5, 16 | `ErrorsFixed`, `MinorErrorsFixedOrCleanup`, `ScanErrorsFoundAndFixedOnline`, `ScanFoundAndFixedLeaks` | changed |
| 3, 6, 7, 13 | `Failed`, `…NeedSpotFix`, `NeedOfflineScanAndFix` | failed |
| 8, 10, 11, 12 | `ScanNeedsRetry`, snapshot errors | scan repeated once, then `Repair-Volume -Scan` decides |

A failure means `chkdsk <X>: /spotfix` (or `/f`) at the next restart, which
`chkdsk-fix-restart` does; its `msg` names the volume, the status and the output lines
naming a file (they carry its id as `<0x1,0x24>` in every language). Over SSH, with no
console, chkdsk writes in the ANSI code page, not the OEM one.

`fix` reads the schedule, not the answer of `Repair-Volume`: on a volume in use it
reports a failure and still writes `autocheck autochk /p \??\X:` to `BootExecute`
(`chkdsk /f` and `/spotfix` write the same entry, after a localised Y/N question). With
the defects recorded by `/scan`, autochk runs a spotfix at boot, seconds long; on a
volume with none recorded (`fix-force`) a full check, minutes to hours on a large disk.
autochk offers to cancel the check for `AutoChkTimeout` seconds, a key press at the PC
skips it: `fix` sets that to `win_workman_chkdsk_fix_countdown` (0, no prompt), and it
stays so for later checks. A volume that can be locked (no page file, not the system
one) is repaired at once by the same call, and nothing is scheduled.

| Variable | Default | |
|---|---|---|
| `win_workman_chkdsk_volumes` | `["C"]` | drive letters |
| `win_workman_chkdsk_fix_countdown` | `0` | `fix`: seconds autochk offers to cancel the check at boot |
| `win_workman_chkdsk_fix_restart_timeout` | `3600` | `fix-restart`: seconds to wait for the host after the restart |

Tests behind these choices: [notes/chkdsk.md](notes/chkdsk.md).

## sfc

| Action | Does |
|---|---|
| `on` *(default)* | reboot first if one is pending (`pkg_utils` `pending_restart`, whoever is logged on; not for `PendingFileRenameOperations` alone), then `sfc /scannow`, then reboot again if the repair needs it. `win_workman_restart: false` skips both reboots |

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_restart` | `true` | reboot before the scan when one is pending, and after it when the repair completes at the next boot; `false` skips both |
| `win_workman_sfc_timeout` | `3600` | seconds sfc may take; past it the host fails, saying what component servicing was doing (sfc runs on, as DISM does under [wim](#wim)). `0`: no limit |

The outcome comes from the `[SR]` lines of this run in `CBS.log` (and any
`CbsPersist_*.log` it rolled over into), copied to `C:\Windows\Logs\sfc_log_file.log`:
`changed` when files were repaired, with their number and the first 20 paths; failed on
"Cannot repair" or "Repair failed" (files in `UnrepairedFiles`), and when no `[SR]` line
was written, i.e. sfc did not scan (e.g. a pending repair that needs a restart). A
repair of boot critical components is only staged until the next boot and DISM refuses
to work meanwhile (0x80070bc9): the result has `RestartRequired: true` and the message
says so, also when the role may not restart. For severe corruption run `wim-repair`
first.

## logoff

| Action | Does |
|---|---|
| `on` *(default)* | log off every session that carries a user, Active or Disconnected (switched away from, dropped from RDP), and wait for them to end |

`win_workman_logoff_timeout_seconds` (default `300`): the task fails if a session is
left. Session 0 (services, the Ansible SSH connection) and system accounts are left out.

## shutdown

| Action | Does |
|---|---|
| `on` *(default)* | `shutdown /s /f /t <win_workman_shutdown_timeout>`, then wait for the host to go offline |
| `wait` / `no_wait` | as `on`, waiting regardless of `win_workman_shutdown_wait` / never waiting |
| `if-nouser` | as `on` only when no user session is open; otherwise report who is logged on. The condition is required: a bare `if` fails |
| `abort`, `a` | `shutdown /a` (never fails) |

A host whose connection port (`ansible_port`, else 22) does not answer from the
controller within 5 s counts as already off, for every action: it prints `PC05 does
not answer on port 22: already off` and is skipped, without an error, so a group whose
hosts are partly off shuts down with exit code 0. The role cannot tell an off host from
one with sshd stopped or the port filtered: both are skipped, the intended trade-off
for a group shutdown. `restart` keeps failing on a host that does not answer.

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_shutdown_timeout` | `30` | seconds of notice, at least 3 (less counts as 3); the logged-on user can cancel with `shutdown /a` |
| `win_workman_shutdown_wait` | `true` | after `on`/`if-nouser`, wait for the host to go offline and fail if it does not |
| `win_workman_shutdown_wait_timeout` | `900` | seconds the wait allows after the delay |

The wait runs on the controller and watches the port of the Ansible connection
(`ansible_port`, else 22) until it
closes: the connection service has stopped, the host is on its way down. ICMP is not
used, since many lab PCs do not answer it. A host going down returns as soon as the port
closes; the timeout is long because Windows installs pending updates in the preshutdown
phase, before sshd stops. A host that stays on fails with `PC05 still answers on port 22
900 s after the shutdown delay: shutdown cancelled (shutdown /a) or stuck`. A
`shutdown.exe` refusing the command fails the task. A shutdown already scheduled (1190),
which may be a reboot or a later one, is aborted and this one sent again; one in
progress (1115) counts as success.

`if-nouser` counts every session with a user, in any state (a locked workstation is
Active, a switched-away or dropped RDP user Disconnected): both may hold unsaved work.
Sessions come from `pkg_utils` `user_sessions` (fact `win_workman_user_sessions`). A host
left on prints `Not shutting down, logged on: LAB_A\student-alice (Active)`. With
autologon a user is always logged on, so `if-nouser` never shuts down.

## ping

| Action | Does |
|---|---|
| `on` *(default)* | `win_ping`: succeeds when the host answers over the Ansible connection |

## wol

Runs on the controller (the dispatcher does not connect to the host for it, so
`wol,chrome` wakes the PC first).

| Action | Does |
|---|---|
| `on` *(default)* | send `win_workman_wol_packets` magic packets to `ansible_mac` (one second apart; a single UDP broadcast is easily lost), to `ansible_broadcast` when set, then wait for `ansible_host:ansible_port` (defaults: the inventory name, 22) |

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_wol_packets` | `3` | magic packets sent |
| `win_workman_wol_timeout` | `300` | seconds to wait for the port |

A host without `ansible_mac` fails with a message that says so.
