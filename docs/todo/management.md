# Management roles (smaller entries)

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md).

## `autoshutdown`: implement the `nouser` mode

**Priority:** P3 — the first release ships `always` only; nothing depends on `nouser` yet  
**Status:** proposed 2026-10-01 — the role shipped the same day with `always` only

`autoshutdown` registers a scheduled task that shuts the host down at the times
in `win_workman_autoshutdown_schedule`. `win_workman_autoshutdown_mode` is
foreseen with two values, `always` (the default) and `nouser`; the first release
implements `always` and its validation rejects `nouser` with an explicit
message (`win_workman_autoshutdown_modes_implemented` in `vars/main.yaml`,
checked in `tasks/schedule.yaml`).

`nouser` shuts down only when no user session is open, in any state, as
`shutdown-if-nouser` does from the controller. The check has to run on the host,
so the task action becomes a PowerShell command instead of a bare
`shutdown.exe`. Use the same session logic as `pkg_utils`
`tasks/user_sessions.yaml`, so a locked or disconnected session keeps the host
on in both roles.

To decide when implementing: whether a host found busy at the scheduled time
stays on until the next trigger, or the trigger repeats (say every 30 minutes
for a few hours) so the host goes down once the last user leaves. A repetition
needs its own variables and a stop time.

Test on the model of `tests/shutdown_if_nouser.yaml` in the project repo:
Active, Disconnected and no session, asserting the host stays on in the first
two and goes offline in the third.

## `wim-repair`: the `esd:`, `iso:` and folder forms of the source

**Priority:** P3 — the common case (`wim:`) is tested; the other forms are not or barely  
**Status:** known gap of `996f5d4` (2026-10-06); folder form first used 2026-11-05;
`iso:` added in `72d039e` (v0.11.0) with no host test in its commit; checked 2026-12-03

`win_workman_wim_repair_source` takes `wim:<path>:<index>`, `esd:<path>:<index>`,
`iso:<path>` (a Microsoft ISO, mounted only when the store is Repairable, its
`sources\install.wim` or `install.esd` used at the edition of
`win_workman_wim_repair_edition`) or a local folder holding the components (a mounted
Windows directory or its `WinSxS`). `996f5d4` tested invalid and missing sources and
full and partial repairs from `wim:`; `esd:` has still never run, and neither has `iso:`
on a host, so an ISO carrying `install.esd` exercises both untested paths.

The folder form ran once, on a production host, on 2026-11-05. A repair from
a `wim:` image of the base build had fixed all but three payloads, which
belonged to component versions installed by later cumulatives and so absent
from the image. The source was a folder `<dir>\Windows\WinSxS\` holding
only the three component directories, copied from a healthy host with the
same versions, plus their three `.manifest` files under `WinSxS\Manifests\`;
`win_workman_wim_repair_source: '<dir>\Windows'`. `RestoreHealth` succeeded
and the following `scan` was `Healthy`, 0 corruptions. Not tested: whether
the manifests are needed, and pointing the source at `WinSxS` instead of
`Windows`.

Since `cb8d02e` (v0.10.0) the `uup_wim` role builds an image of the host's exact build
from UUP dump, cumulative included, which is the documented source when Windows Update
and the Microsoft ISO fail (`roles/uup_wim/meta/mcp.yaml`). That covers the case the
folder form was improvised for. To do: run `iso:` (with an ISO holding `install.esd`)
on a test VM; then decide whether the folder form is still worth a note in
`docs/roles/management/system-tools.md` as a last resort, or whether `uup_wim` makes it
unnecessary.

---

## `scoobe`: confirm that `off` keeps the page away after a cumulative

**Priority:** P3 — a nuisance on the lab PCs after updates, no data at risk  
**Status:** role written 2026-11-04; first test inconclusive

The role exists (`docs/roles/management/scoobe.md`) and writes its three
per-user values correctly: `info`, `off` twice (the second a no-op) and
`off`/`on`/`on` back to the initial state on two lab hosts, then `off` on a
whole lab of 28 hosts, 141 profiles, none unavailable. What is not proven is
that the values stop the page.

Test of 2026-11-04 on two identical lab hosts, one with `off` and one without,
after the preview cumulative KB5127936 (26300.9818, the update after which the
page had been seen on another lab): the page showed on neither at the first
logon of the same domain user. Both ran `UserOOBEBroker.exe`, and the shell
logon task `RemoveTempOOBEUser` (Microsoft-Windows-Shell-Core/Operational,
events 62170/62171) ran with flags `132116` on the host without the values and
`1044` on the one with them. The only difference is bit `0x20000`, so it may
be the "offer SCOOBE" decision that the values switch off. That is an
inference, not documented by Microsoft.

- Watch the host without the values over the following days: if the page
  appears there and never on hosts with `off`, the role is confirmed.
- If it appears on a host with `off`, find which value Windows 26H2 actually
  reads (whether Pro honours the CloudContent user policy is still open).

## `w32time`: a role for the Windows time service

**Priority:** P2 — in implementation  
**Status:** proposed 2026-11-11; plan agreed 2026-12-10, implementation started

No role manages the clock. On workgroup hosts Windows polls
`time.windows.com` every 32768 s by default (`SpecialPollInterval`), and
W32Time is trigger-started, so it is often stopped after boot and the source
reads "Local CMOS Clock". Clocks drift by minutes, and by days on hosts with a
failing RTC. W32Time also refuses corrections larger than
`MaxPosPhaseCorrection`/`MaxNegPhaseCorrection` (15 h on a workgroup host).
The fix applied so far by hand: `SpecialPollInterval` 3600, `w32tm /config
/manualpeerlist:<server>,0x9 /syncfromflags:manual /update`, a restart of the
service and `w32tm /resync /force`.

Domain members are a different case: they take their time from the domain
hierarchy (`NT5DS`, signed NTP from the DC; a Samba DC needs chrony or ntpd
with `ntp_signd`), and a skew over 5 minutes breaks Kerberos. The role tells
the two apart on each host, at run time.

### Plan

**Phase 0 — measure, read only.** On a Windows test VM, in a workgroup and
then joined to the test domain: `W32Time\Parameters`, `TimeProviders\NtpClient`,
`W32Time\Config`, the policy keys, service start mode and triggers
(`sc qtriggerinfo w32time`), `w32tm /query /status /verbose`, `/source`,
`/peers`, the Time-Service and Kernel-General events since boot, the offset
with `w32tm /stripchart`. Gives the values `off` restores, the phase
correction limit of domain members, and whether "event 37 without event 35"
is normal before the first poll.

**Phase 1 — the role** (management family, like `display_scale`):

| Variable | Type | Default | |
|---|---|---|---|
| `win_workman_w32time_mode` | str | `auto` | `auto`, `ntp`, `domain`; a task argument wins (`w32time-on-ntp`) |
| `win_workman_w32time_servers` | list | `["time.windows.com"]` | also a comma-separated string (surveys) |
| `win_workman_w32time_poll_interval` | int | `3600` | seconds, `ntp` mode only, 64–604800 |
| `win_workman_w32time_override_domain` | bool | `false` | allows `ntp` on a domain member |
| `win_workman_w32time_max_offset` | int | `2` | seconds; above it `info` reports the host out of sync |
| `win_workman_w32time_resync_timeout` | int | `60` | seconds to wait for a sample after a resync |

`detect.yaml`, shared by every action, reads the domain role, the current
configuration, the policy keys and the service, and resolves the effective
mode: a domain controller (`DomainRole` ≥ 4) fails; `auto` gives `domain` on a
member and `ntp` otherwise; `domain` on a workgroup host fails; `ntp` on a
member fails without `override_domain`; policy keys present give `policy`, in
which `on`/`off` warn and write nothing.

- `info` (default action, read only): status, source, stratum, last sync,
  offset measured against the source, clock jumps since boot (Kernel-General
  1) and the last sync or error event. Verdict: `ok`, `offset`, `stale`,
  `cmos`, `unreachable`, `dc_no_ntp`, `policy`. Fact `win_workman_w32time`.
- `on`: `ntp` mode writes the peer list (`,0x9`), `syncfromflags:manual` and
  `SpecialPollInterval` only when they differ; `domain` mode restores
  `domhier` when `Type` is not `NT5DS` and writes no server. Both set the
  service to automatic (delayed start), restart it only when the
  configuration changed, then run `resync`.
- `resync`: measures the offset; always corrects, however large: when the
  offset exceeds the phase correction limit, raises both limits to
  `0xFFFFFFFF` for the resync and restores them in an `always`, so a domain
  member still takes signed time from the DC. `w32tm /resync /force`
  (`/rediscover` on a member), retried up to `resync_timeout`; reports the
  offset before and after.
- `off`: the Windows defaults measured in phase 0, per mode.

Then `meta/mcp.yaml`, `docs/roles/management/w32time.md`, `docs/index.md`,
`tools/fleet_skills.py`, `tools/check_task_names.py`.

**Phase 2 — test** (`tests/w32time.yaml` in win_edulab). Workgroup: `info` on
the baseline; `on` and its assertions; a second `on` unchanged; clock +1 h and
+2 days, `resync` corrects and the limits are restored; the same with public
NTP servers other than the default (ntp1/ntp2.inrim.it); `off` back to the
phase 0 values. Domain: `on` in `auto` gives `NT5DS` from the DC; `ntp`
refused without `override_domain`; clock +10 min breaks the secure channel,
`resync` repairs it; chrony stopped on the DC gives `dc_no_ntp`; a policy key
gives `policy`. Optional: `web_lock` with an external server gives
`unreachable`.

**Phase 3 — release** 0.16.0 with `tools/release.sh`, pin in win_edulab.

**Phase 4 — playbooks** in win_edulab: `time_sync.yaml` (`w32time-on`; survey
`w32time_mode`, `w32time_servers`, `w32time_poll_interval`) and
`time_check.yaml` (`w32time-info`), both through `wf_step.yaml` and passing
on `wf_w32time`; `wf_report.yaml` prints verdict and offset per host;
`docs/playbooks.md` with a note on `web_lock` (a server outside the lab
subnet is blocked while locked: allow it or use a local one).

## `veyon`: manage the predefined applications and websites

**Priority:** P3 — the lists are filled by hand today, one teacher profile at a time  
**Status:** proposed 2026-11-21

The *Start application* and *Open website* menus of Veyon Master read two lists:

- the global configuration, `HKLM\SOFTWARE\Veyon Solutions\Veyon\DesktopServices`,
  values `PredefinedApplications` and `PredefinedWebsites`. This is the only list
  the Veyon Configurator shows, and it applies to every user of the master;
- the per-user file `%APPDATA%\Veyon\Config\VeyonMaster.json`, section
  `DesktopServices`, where the entries a teacher adds from the master end up.
  The master rewrites this file when it closes.

An entry visible in the master but missing from the Configurator is therefore a
per-user one, and other accounts on the same teacher PC do not see it. Moving
such an entry to the global list was done by hand: write the value, then remove
the entry from the profile with the master closed.

The registry value is a string `@@JsonValue(<base64>)`, where the base64 encodes
UTF-8 JSON `{"a":[...]}`, the same form as `BuiltinDirectory/NetworkObjects`. Each
item is `{"Name", "Path", "Type", "Uid"}`: `Type` 1 is an application (`Path` is
the command line run on the clients), 2 a website (`Path` is the URL); `Uid` is
a braced GUID. `veyon-cli config get DesktopServices/PredefinedApplications`
reads it back as a plain JSON array.

Proposed:

- variables `win_workman_veyon_predefined_applications` and
  `win_workman_veyon_predefined_websites`, lists of `{name, path}` (default
  undefined: leave the lists alone, so that existing hand-made entries survive);
- written by `veyon-config` on master hosts, with a `Uid` derived from the
  name (a name-based UUID) so that reruns are idempotent and do not reorder
  entries in the menu;
- optionally, `veyon-config` reports the per-user entries it finds under
  `C:\Users\*\AppData\Roaming\Veyon\Config\VeyonMaster.json`, without
  removing them: the master shows both lists, so a per-user copy of a global
  entry appears twice.

To check when implementing: whether the master deduplicates a global and a
per-user entry with the same `Uid`, and whether writing the value with
`veyon-cli config set` accepts a JSON array or needs the import of a whole
configuration file.

## `optimize`: an analysis alone, without defragmenting HDDs

**Priority:** P3 — an improvement; what the role does now is what its docs say  
**Status:** proposed 2026-11-27

`optimize-on` calls `Optimize-Volume` without an operation, so Windows picks
it by media type: retrim on SSDs, analysis *and* defragmentation on HDDs.
`win_workman_optimize_defrag` only adds `-Defrag`, forcing it on SSDs too.
There is no way to learn how fragmented an HDD is without defragmenting it,
which keeps a lab PC busy for long: on a Windows 11 VM whose disk reads as an
HDD (cockpit-fleet's lab, 27 November) a run "without defrag" made eight
passes and took about 9 minutes, fragmentation from 7% to 1%. An assistant
of cockpit-fleet, reading `defrag` as the question of the playbook, had even
offered "analysis only" to the user (the skill of ansible-win_edulab now says
there is none).

What to change: a variable `win_workman_optimize_analyze` (bool, false) that
calls `Optimize-Volume -Analyze` instead, reporting the fragmentation and
changing nothing (`$Ansible.Changed = $false`); or an action `analyze`
beside `on`, which fits the task strings better (`optimize-analyze`). With
it, `meta/mcp.yaml`, `docs/roles/management/optimize.md`, the catalog of
the skill (`tools/fleet_skills.py`) and, in ansible-win_edulab, the row of
`maint_optimize` in its skill and in `docs/playbooks.md`.

Test: on an HDD (or a VM disk read as one), `optimize-analyze` leaves the
fragmentation as it was and reports it; on an SSD it reports the retrim not
needed; `optimize-on` as before.

## `web_lock`: allow or block lists of sites

**Priority:** P3 — second step of `web_lock`, asked for when the role was written  
**Status:** proposed 2026-12-04

`web_lock-on` blocks everything outside the lab network. The next step is a lock by
lists: only some sites (the school's platform, a reference site), or everything but
some.

Allowing sites by IP address in the firewall rule does not work: most sites sit on
shared CDN addresses, and an allowed CDN address lets Tor's meek bridge (domain
fronting) and any other site on that CDN through; the addresses also change. A
blocklist by address is just as weak (snowflake, webtunnel). What holds:

- The firewall lock stays as it is, with one more allowed address: a filtering proxy
  (in the lab, or on the controller) that decides by host name and checks the TLS SNI
  against the CONNECT target, so a fronted request is refused.
- The browsers get the proxy by policy (Edge/Chrome `ProxySettings`, Firefox
  `policies.json`), and `URLAllowlist`/`URLBlocklist` as a second layer for the
  in-browser view.
- A blocklist mode (everything but some sites) cannot stop Tor through the proxy
  unless the proxy refuses CONNECT to bare addresses and to non-443 ports; to be
  decided whether that mode is worth having.

To decide: where the proxy runs (a container on the controller, a service on the
teacher's PC), which software (Squid with `ssl_bump peek` for the SNI, or something
smaller), and whether the role installs it or only points the hosts to it.

## `wu-run`: retry paths not exercised on a host

**Priority:** P2 — written in v0.14.0, only part of it seen working  
**Status:** proposed 2026-12-09 at `776389c` (v0.14.0)

`run_retry.yaml` tries a failed round again when WUA was busy (0x80240016, 0x80240035,
0x8007139F, or a pending reboot) or a download failed (codes in `roles/wu/vars`).
Seen working on a VM: the initial `servicing_wait`, a real 0x80240016 refusal while a
competing install ran, 0x8007139F gone on the next run, and the busy path (wait,
restart, log line) driven by a harness with a real pending reboot.

Not seen yet:

- the codes read from System events 20/31 when `win_updates` reports 0 (the
  `update_errors.ps1` parser has not met a real event yet);
- a download retry (a network fault during a round: block the WU endpoints on a VM);
- a full run where a retried round is followed by a normal one, with the merge of
  `not_offered_again` and the report line "Tried again".

Test: on a VM from `baseline` with pending updates, start `wu-run`, and during the
first round start a competing `UsoClient StartInstall` (busy) or drop the outbound
HTTPS with a firewall rule for a minute (download); check `retry_log` and the report.
