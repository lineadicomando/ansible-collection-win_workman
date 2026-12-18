# Management roles (smaller entries)

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md).

## `wu-run`: retry paths not exercised on a host

**Priority:** On hold — waits for a lab run that meets the cases below  
**Status:** stalled-download path done 2026-12-16 (v0.30.0); events path done 2026-12-16
on a test VM; the rest waits for evidence from production (2026-12-16)

`run_retry.yaml` retries a failed round when WUA was busy (0x80240016, 0x80240035,
0x8007139F, or a pending reboot) or a download failed (codes in
`roles/wu/vars/main.yaml`). Seen on a VM: the initial `servicing_wait`, 0x8007139F
gone on the next run, the busy path with a real pending reboot, a stalled download
stopped by the watch of `files/download.ps1` and retried, and the codes read from
System event 20 when `win_updates` reports 0 (0x80240016 and 0x80240035, classified
busy, restart, retry; how it was reproduced: the `wu` field notes, "Failed rounds tried
again").

Found on 2026-12-16: with HTTPS dropped halfway the agent never fails a download
(`No-Progress-Timeout 4294967295`, Delivery Optimization jobs Downloading or Paused,
no event 31 in 29 minutes): hence the watch. Cancelling `win_updates` from outside
does not work: its cancel event aborts the WUA job but deadlocks its pipe with the
poll. Restarting `DoSvc` leaves the jobs Paused, then fails them with 0x800706BA
once the network is back: a candidate for the download family if it is met for real.

Not seen, and not reproducible on a VM without faking the network: a download code of
the family returned by WUA, or an event 31 read for one (the stall gives none). In an
install round a search or download that fails as a whole is retried when its code is in
the download family (read from the `win_updates` message, `run_retry.yaml`, since
`68da43b`). Open: whether other transient search failures (0x80240438) and those of the
optional rounds (`run_optional.yaml`, no code read) should be retried too. Resume when a
lab report shows a round failed on a download code, or a search that failed and passed
on a second run: check the "Tried again" line and the codes in the report.

## `autoshutdown`: implement the `nouser` mode

**Priority:** P3 — nothing depends on `nouser` yet  
**Status:** still rejected by validation (checked 2026-12-16)

`win_workman_autoshutdown_mode` accepts `always` only: `nouser` is listed but missing
from `win_workman_autoshutdown_modes_implemented` (`vars/main.yaml`), checked in
`tasks/schedule.yaml`. `nouser` shuts down only when no user session is open in any
state, as `shutdown-if-nouser` does from the controller; the check runs on the host, so
the task action becomes a PowerShell command using the logic of
`pkg_utils/tasks/user_sessions.yaml` (locked or disconnected keeps the host on).

To decide: a host busy at the trigger stays on until the next one, or the trigger
repeats (e.g. every 30 minutes until a stop time; own variables). Test on the model of
`tests/shutdown_if_nouser.yaml` (project repo): Active, Disconnected, no session; on,
on, off.

## `optimize`: a host fails when Windows' own optimization holds the volume

**Priority:** P1 — marks lab PCs failed in maintenance workflows, on most rounds  
**Status:** cause confirmed from a second lab 2026-12-18 (v0.32.0); not built; nothing
in `roles/optimize` (checked 2026-12-18)

`act_on.yaml` calls `Optimize-Volume` with no check before it, and on failure reports
only `$_.Exception.Message` (the loop then "Module failed: Unknown error").

Seen in two labs, both in a maintenance workflow (wol, restart settle, chkdsk,
wim-scan, sfc, optimize; `wf_tolerant`):

- 2026-12-17, 1 PC of 31 (SATA SSD, healthy volume, no disk or NTFS events):
  "Optimize-Volume failed on drive C: Failed", within a minute of the scheduled task
  `\Microsoft\Windows\Defrag\ScheduledDefrag` starting; Windows completed the retrim
  of C: (Defrag event 258) six seconds later.
- 2026-12-18, 8 PCs of 30 (NVMe SSD): "Optimize-Volume failed on drive C: Another
  volume optimization operation is currently in progress on the volume." On the 7
  PCs read, `ScheduledDefrag` (`defrag.exe -c -h -o -$`, child of svchost: the
  automatic maintenance) had started 9–12 minutes earlier, during chkdsk, after an
  earlier run cancelled at the end of idle (event 264, 0x89000006). A rerun 9 minutes
  later failed again on 7 of 8; the task ran **20–27 minutes** and ended with retrim
  *and* defragmentation of C: (two 258 events), 0x0; a third run, after it, succeeded
  on 7/7. Why it lasts that long on an NVMe is not known.

So the collision is the norm, not an edge case: the workflow leaves the PCs idle for
~20 minutes (chkdsk, wim-scan, sfc), exactly when Windows starts its maintenance, and
PCs switched on well before the round do not avoid it. The same failure can show
either message (the first one is generic).

To do (operator request 2026-12-18: skip a busy PC rather than fail it):

- A read-only check before each volume, its own script in the role, not a check
  inside `servicing_state` (defragsvc is not component servicing; merging them would
  make `wim` wait on defrag and vice versa); the result shape `{busy, reasons, since}`
  as `pkg_utils/tasks/servicing_wait.yaml`. Signals: `ScheduledDefrag` State Running
  (since `LastRunTime`); a `defrag.exe` process (PID, start, command line;
  `Optimize-Volume` goes through defragsvc and starts none, so it is not its own).
  With several volumes, `-c` in the command line means all of them. No Defrag event
  parsing to tell which volume is busy: the text is localised.
- `win_workman_optimize_when_busy`: `skip` (default) | `wait` | `fail`.
  - `skip`: no `Optimize-Volume` on that volume, neither failed nor changed, the reason
    in the result and the log (`C: skipped: another optimization is already running
    (ScheduledDefrag since 08:33, defrag.exe PID 1234); Windows is optimizing the volume
    itself`). Default because Windows is doing the same work, and a wait as long as
    the one seen (27 min) would hold the whole lab's step, the run ending with its
    slowest host.
  - `wait`: poll every 30 s (`until`/`retries`, as `servicing_wait`) up to
    `win_workman_optimize_wait_timeout` (default 1800; 600 would not have been enough
    on any of the 7 PCs), then run `Optimize-Volume` anyway rather than reading Defrag
    events to judge the volume "done by Windows": event text is localised, a 258 may be
    an analysis only, and a Windows retrim does not satisfy
    `win_workman_optimize_defrag: true`; a retrim right after another takes seconds. On
    timeout: skip with the reason (decide: or fail).
  - `fail`: today's behaviour, with the reason instead of "Unknown error".
- Safety net for check-then-act (in the first report the task started after the role's
  check would have run): when `Optimize-Volume` fails, read the signals again; busy →
  handled as `when_busy` says, else fail. Not by the message text (localised), and not
  by the error code alone (the first report had a generic "Failed"): by the signals,
  with the CIM error code / HRESULT now lost added to the message either way.
- A per-volume result the reports can show, e.g.
  `{drive: "C:", busy: true, action: skipped, by: ScheduledDefrag, since, pid}`; in
  ansible-win_edulab, `wf_report` and the Fleet skills then show "skipped (busy)"
  instead of nothing.
- No `Stop-ScheduledTask` by default; no disabling of `ScheduledDefrag` around the
  workflow in win_edulab (changes the PCs, and a missed restore leaves them without
  automatic optimization). Complement, in the win_edulab skills and Fleet workflows:
  run optimize right after restart settle, before the long idle steps; it narrows the
  window, it does not close it (on 2026-12-18 the maintenance had started during
  restart settle).
- Docs: `meta/mcp.yaml` (the new variables), `docs/roles/management/optimize.md`,
  `CHANGELOG.md`.

Test on a VM (a virtual disk retrims in seconds: widen the window with
`defrag C: /X` or `/D` in another session): idle host, runs at once (no regression);
`Start-ScheduledTask` of `ScheduledDefrag` then `optimize-on`, skipped with the reason,
the other hosts of the run optimized; a manual `defrag` process, skipped naming it; the
task started *during* `Optimize-Volume`, the safety net; `when_busy: fail`, fails with
the reason; `when_busy: wait` with `win_workman_optimize_wait_timeout: 60` and a long
run, ends in time with the reason.

Meanwhile, without a release: a PC failed with either message is not faulty. Check
read-only `ScheduledDefrag`, `defrag.exe` and Defrag events 258/264; rerun optimize on
those PCs only once the task is back to Ready (an immediate rerun fails again).

## `optimize`: an analysis alone, without defragmenting HDDs

**Priority:** P3 — an improvement; the role does what its docs say  
**Status:** proposed 2026-11-27; no `analyze` in `roles/optimize` (checked 2026-12-16)

`optimize-on` calls `Optimize-Volume` without an operation: retrim on SSDs, analysis
*and* defragmentation on HDDs; `win_workman_optimize_defrag` only forces `-Defrag`.
There is no way to read an HDD's fragmentation without defragmenting it (~9 minutes on
a VM disk seen as an HDD).

Add an action `optimize-analyze` (`Optimize-Volume -Analyze`, report the
fragmentation, `$Ansible.Changed = $false`), with `meta/mcp.yaml`,
`docs/roles/management/optimize.md`, `tools/fleet_skills.py`, and in
ansible-win_edulab the `maint_optimize` row of its skill and `docs/playbooks.md`. Test:
on an HDD the fragmentation is unchanged and reported; on an SSD retrim reported not
needed; `optimize-on` as before.

## `scoobe`: confirm that `off` keeps the page away after a cumulative

**Priority:** P3 — a nuisance on the lab PCs after updates, no data at risk  
**Status:** role written 2026-11-04; first test inconclusive; needs a lab observation

The role writes its three per-user values correctly (`info`, idempotent `off`,
`off`/`on` round trip; `off` on a lab of 28 hosts). Unproven: that they stop the page.
On 2026-11-04, after KB5127936, the page showed on neither of two hosts (one with
`off`); `RemoveTempOOBEUser` (Shell-Core/Operational 62170/62171) ran with flags
`132116` without the values and `1044` with them: bit `0x20000` may be the "offer
SCOOBE" decision (inference, undocumented).

- If the page appears on hosts without the values and never on hosts with `off`, the
  role is confirmed.
- If it appears on a host with `off`, find which value 26H2 reads (whether Pro honours
  the CloudContent user policy is open).

## `wim-repair`: the `esd:`, `iso:` and folder forms of the source

**Priority:** P3 — the common case (`wim:`) is tested  
**Status:** all three forms parsed in `act_repair.yaml` (checked 2026-12-16); `esd:`
never run, `iso:` never run on a host, folder form run once

`996f5d4` tested invalid and missing sources and full and partial repairs from `wim:`.
The folder form worked once on a production host (2026-11-05, details in
[archive](archive.md#wim-repair-from-a-folder-2026-11-05)); `uup_wim` (since v0.10.0)
now builds an image of the host's exact build, the case that form was improvised for.

Next: `iso:` on a test VM with an ISO holding `install.esd` (exercises both untested
paths). Then decide whether the folder form stays in
`docs/roles/management/system-tools.md` as a last resort; note that the invalid-source
message lists `wim:`, `iso:` and a folder but not `esd:`.

## `web_lock`: allow or block lists of sites

**Priority:** P3 — second step of `web_lock`, asked for when the role was written  
**Status:** proposed 2026-12-04; nothing in `roles/web_lock` yet (checked 2026-12-16)

`web_lock-on` blocks everything outside the lab network and
`win_workman_web_lock_allow`; next, only some sites, or all but some (a mode such as
`web_lock-on-list`). Allowing by IP in the firewall fails: shared CDN addresses let
Tor's meek (domain fronting) and any co-hosted site through, and addresses change;
blocking by address is as weak (snowflake, webtunnel). What holds:

- the firewall lock as is, plus one allowed address (`win_workman_web_lock_allow`): a
  filtering proxy deciding by host name and checking the TLS SNI against the CONNECT
  target (refuses fronting);
- browsers get the proxy by policy (Edge/Chrome `ProxySettings`, Firefox
  `policies.json`), with `URLAllowlist`/`URLBlocklist` as a second layer;
- a blocklist mode cannot stop Tor unless the proxy refuses CONNECT to bare addresses
  and non-443 ports: decide whether that mode is worth having.

To decide: where the proxy runs (container on the controller, service on the teacher's
PC), which software (Squid `ssl_bump peek`, or smaller), whether the role installs it
or only points the hosts to it.

## `veyon`: manage the predefined applications and websites

**Priority:** P3 — the lists are filled by hand, one teacher profile at a time  
**Status:** proposed 2026-11-21; not in `roles/veyon` (checked 2026-12-16)

Veyon Master's *Start application* / *Open website* menus read two lists: global,
`HKLM\SOFTWARE\Veyon Solutions\Veyon\DesktopServices` values `PredefinedApplications`
and `PredefinedWebsites` (the only one the Configurator shows); and per user,
`%APPDATA%\Veyon\Config\VeyonMaster.json` section `DesktopServices` (what a teacher
adds; rewritten when the master closes, invisible to other accounts).

The registry value is `@@JsonValue(<base64>)` of UTF-8 JSON `{"a":[...]}` (same form as
`BuiltinDirectory/NetworkObjects`); items `{"Name", "Path", "Type", "Uid"}`, `Type` 1
application (`Path` = command run on the clients), 2 website (URL), `Uid` a braced
GUID. `veyon-cli config get DesktopServices/PredefinedApplications` reads it as JSON.

Proposed: `win_workman_veyon_predefined_applications` / `_websites`, lists of
`{name, path}`, default undefined (leave the lists alone); written by `veyon-config` on
master hosts with a name-based UUID as `Uid` (idempotent, no reordering); optionally
report the per-user entries found in every profile's `VeyonMaster.json` without
removing them (a per-user copy of a global entry shows twice). Check: whether
the master deduplicates equal `Uid`s, and whether `veyon-cli config set` takes a JSON
array or needs a whole configuration import; call `veyon-cli` through
`files/veyon_cli.ps1` (`Invoke-VeyonCli`: 4.10/4.11 crash on exit, success is the `[OK]`
line).

## Windows recent items: turn off for every program

**Priority:** P3 — improvement, on request  
**Status:** proposed 2026-12-18

`libreoffice-history-off` and `vlc-history-off` stop each program's own list, but
both programs still call `SHAddToRecentDocs`, so `Recent\*.lnk`, the jump lists and
`HKCU\...\Explorer\RecentDocs` keep growing (seen with LibreOffice 26.2 on a Windows
test VM). Windows turns that off for every program with the Explorer policies
`NoRecentDocsHistory` and `ClearRecentDocsOnExit` (HKLM or per user). A management
role, or an action of an existing one, would cover every program at once; check the
effect on Quick Access and on the Office-style "recent" of other apps before choosing
the scope.
