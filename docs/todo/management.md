# Management roles (smaller entries)

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md).

## `wu-run`: retry paths not exercised on a host

**Priority:** P2 — written in v0.14.0, only part of it seen working  
**Status:** proposed 2026-12-09; download path done 2026-12-16 (v0.30.0); events path tried 2026-12-16, not reached

`run_retry.yaml` retries a failed round when WUA was busy (0x80240016, 0x80240035,
0x8007139F, or a pending reboot) or a download failed (codes in
`roles/wu/vars/main.yaml`). Seen on a VM: the initial `servicing_wait`, a real
0x80240016 while a competing install ran, 0x8007139F gone on the next run, the busy
path (wait, restart, log line) with a real pending reboot; since 2026-12-16 a stalled
download stopped by the watch of `files/download.ps1`, retried, and followed by a
normal round (merge, "Tried again" line); the same day the busy path again (a
competing `UsoClient StartInstall` staged a reboot before the install): the two updates
Windows installed itself during the retry were reported `[not installed]`, since WUA
refused the call before giving them a code; the merge now marks them `not offered
again` too.

Found on 2026-12-16: with HTTPS dropped halfway the agent never fails a download
(`No-Progress-Timeout 4294967295`, Delivery Optimization jobs Downloading or Paused,
no event 31 in 29 minutes): hence the watch. Cancelling `win_updates` from outside
does not work: its cancel event aborts the WUA job but deadlocks its pipe with the
poll. Restarting `DoSvc` leaves the jobs Paused, then fails them with 0x800706BA
once the network is back: a candidate for the download family if it is met for real.

Not seen yet:

- codes read from System events 20/31 when `win_updates` reports 0
  (`files/update_errors.ps1` has not met a real event): the competing install has to
  start once `win_updates` is installing, not before, to get 0x80240016 rather than a
  pending reboot;
- a download code of the family returned by WUA (the stall gives none).

Whether a transient search failure should be retried like a download is still open
(since `eecea9a` a failed search fails the round).

Test: on a VM from `baseline` with pending updates, start `wu-run`; once the first
round's `Install updates` is running (after `Download updates, ending a stalled
download`), start a competing `UsoClient StartInstall`; check that the report shows
`[failed 0x80240016]` read from the events and the retry line.

Tried 2026-12-16 on a test VM from `baseline` (25H2 26200.6584), not reached:
- round 1 failed again with "A reboot is required before more updates can be
  installed" (no code): Windows staged the cumulative itself during the ~15 minutes
  of the download, as in the earlier busy run. The busy path took it (restart, round
  2 installed KB5143579 to 26200.10251, round 3 found nothing): the only install
  window of the run was taken by Windows. A second `wu-run` found 0 updates (Windows
  had installed the .NET and Defender updates left "not offered again" by itself);
- the controller cannot time the competing install: the run log is written in
  blocks, a `TASK [... Install updates ...]` header shows up with its result;
- on the host, `Microsoft.Update.Installer` gives E_ACCESSDENIED from a network
  logon; System event 43 (WindowsUpdateClient, installation started) is readable and
  is a usable trigger, but it marks an install already under way.
Next attempt needs Windows kept from installing on its own during the download
and a competitor that holds the install when `win_updates` calls it: e.g. a
SYSTEM scheduled task installing one small update through WUA, started when
`download.ps1` ends on the host, from `baseline` with automatic updates held back.

## `autoshutdown`: implement the `nouser` mode

**Priority:** P3 — nothing depends on `nouser` yet  
**Status:** still rejected by validation (checked 2026-12-15)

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

## `optimize`: an analysis alone, without defragmenting HDDs

**Priority:** P3 — an improvement; the role does what its docs say  
**Status:** proposed 2026-11-27; no `analyze` in `roles/optimize` (checked 2026-12-15)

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
**Status:** all three forms parsed in `act_repair.yaml` (checked 2026-12-15); `esd:`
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
**Status:** proposed 2026-12-04; nothing in `roles/web_lock` yet (checked 2026-12-15)

`web_lock-on` blocks everything outside the lab network; next, only some sites, or all
but some. Allowing by IP in the firewall fails: shared CDN addresses let Tor's meek
(domain fronting) and any co-hosted site through, and addresses change; blocking by
address is as weak (snowflake, webtunnel). What holds:

- the firewall lock as is, plus one allowed address: a filtering proxy deciding by host
  name and checking the TLS SNI against the CONNECT target (refuses fronting);
- browsers get the proxy by policy (Edge/Chrome `ProxySettings`, Firefox
  `policies.json`), with `URLAllowlist`/`URLBlocklist` as a second layer;
- a blocklist mode cannot stop Tor unless the proxy refuses CONNECT to bare addresses
  and non-443 ports: decide whether that mode is worth having.

To decide: where the proxy runs (container on the controller, service on the teacher's
PC), which software (Squid `ssl_bump peek`, or smaller), whether the role installs it
or only points the hosts to it.

## `veyon`: manage the predefined applications and websites

**Priority:** P3 — the lists are filled by hand, one teacher profile at a time  
**Status:** proposed 2026-11-21; not in `roles/veyon` (checked 2026-12-15)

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
array or needs a whole configuration import.
