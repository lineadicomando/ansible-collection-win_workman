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

**Priority:** P1 — marks lab PCs failed in maintenance workflows, and can come back on
any round  
**Status:** reported from a lab 2026-12-17 (v0.31.0); not reproduced yet; nothing in
`roles/optimize` (checked 2026-12-17)

`act_on.yaml` calls `Optimize-Volume` with no check before it, and on failure reports
only `$_.Exception.Message`. Reported from a lab: on one PC (SATA SSD, healthy volume,
no disk or NTFS events) `optimize-on` failed with "Optimize-Volume failed on drive C:
Failed" (the loop then "Module failed: Unknown error") within a minute of the scheduled
task `\Microsoft\Windows\Defrag\ScheduledDefrag` starting; Windows completed the
retrim of C: (Defrag event 258) six seconds later, so the work was done. The same
morning the automatic maintenance had started twice and been cancelled (event 264,
0x89000006) as the PC left idle: during a maintenance round the PCs are often idle, so
the collision can recur, and longer on HDDs. Not verified: that a concurrent
optimization is what makes `Optimize-Volume` fail this way.

To do, after reproducing:

- A read-only check before each volume, on the model of
  `pkg_utils/tasks/servicing_wait.yaml` (`until`/`retries` every 30 s,
  `failed_when: false`, result `{busy, reasons, since}`), but its own script in the
  role, not a check inside `servicing_state` (defragsvc is not component servicing;
  merging them would make `wim` wait on defrag and vice versa). Signals:
  `ScheduledDefrag` State Running; a `defrag.exe` process (`Optimize-Volume` goes
  through defragsvc and starts none, so it is not its own). Bound:
  `win_workman_optimize_wait_timeout` (default 1800, 0 = do not wait).
- Retry once on failure: check-then-act leaves a gap (in the report the task started
  after the role did). When `Optimize-Volume` fails, read the signals again; if busy,
  wait and retry, else fail. Either way the message names what was running and since
  when, plus the CIM error code / HRESULT now lost.
- After a wait, run `Optimize-Volume` again rather than reading Defrag events to judge
  the volume "done by Windows": event text is localised, a 258 may be an analysis
  only, and a Windows retrim does not satisfy `win_workman_optimize_defrag: true`. A
  retrim right after another takes seconds.
- No `Stop-ScheduledTask` by default; no disabling of `ScheduledDefrag` around the
  workflow in win_edulab (changes the PCs, and a missed restore leaves them without
  automatic optimization).
- Docs: `meta/mcp.yaml` (the new variable), `docs/roles/management/optimize.md`,
  `CHANGELOG.md`.

Test on a VM (a virtual disk retrims in seconds: widen the window with
`defrag C: /X` or `/D` in another session): idle host, runs at once; `Start-ScheduledTask`
of `ScheduledDefrag` then `optimize-on`, waits and the log says why; the task started
*during* `Optimize-Volume`, the retry; `win_workman_optimize_wait_timeout: 60` with a
long run, fails in time with the reason.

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
