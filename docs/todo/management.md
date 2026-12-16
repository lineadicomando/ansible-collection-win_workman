# Management roles (smaller entries)

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md).

## `shutdown`: a host already off fails the run

**Priority:** P1 — correctness bug in the common use (shutting down a whole group
whose hosts are partly off already)  
**Status:** proposed 2026-12-16 at v0.29.0, reproduced on a Windows test VM

Shutting down a group without knowing which hosts are on is the normal use: a host
that does not answer is already off and must count as done, not fail.

What happens: `shutdown` on a host that is off ends `UNREACHABLE`, play recap
`unreachable=1`, `ansible-playbook` exit code 4 (the MCP run log counts `unreachable`
as a bad status, so cockpit-fleet shows the run as failed). Reproduced with
`run_tasks t=[shutdown]` on a VM shut off: it fails in
`pkg_utils/secure_dir.yaml` "Secure the machine-wide directories", `ssh: connect to
host ... port 22: No route to host`.

Cause, in order:

1. **Dispatcher.** `dispatcher/tasks/dispatch_task.yaml:3-16` runs
   `pkg_utils/remote_tmp` (ACL of the remote temporary directories) before the first
   task that is not in `_win_workman_controller_schemas`
   (`dispatcher/vars/main.yaml:7`, holds `wol` only). That connects to the host, so
   the run dies before the `shutdown` role starts.
2. **`act_on` is already right.** `shutdown/tasks/act_on.yaml:2-9` checks the SSH
   port from the controller (`wait_for`, 5 s, `failed_when: false`), and the
   command and the wait are skipped when it does not answer (`:30`). `no_wait` and
   `wait` go through `act_on`. Once the dispatcher lets it run, an off host is a
   `skipping`, but with no message saying the host is already off.
3. **`act_if.yaml` has no check.** `shutdown-if-nouser` calls
   `pkg_utils/user_sessions` (`:12-15`) straight away: still UNREACHABLE on an off
   host after the dispatcher fix.
4. **`act_abort.yaml`** runs `shutdown /a` on the host: UNREACHABLE on an off host,
   where there is nothing to abort.

What to change:

- Dispatcher: a second list, e.g. `_win_workman_no_remote_tmp_schemas` (`wol`,
  `shutdown`), skipped by the ACL step only; `_win_workman_controller_schemas`
  keeps its meaning. The `_win_workman_remote_tmp_done` flag stays false, so a task
  after `shutdown` in the same list still gets the ACL. `shutdown` needs no ACL: it
  runs `win_powershell` as the connecting user and stages nothing.
- Move the port check of `act_on` into a shared `shutdown/tasks/reachable.yaml`
  and use it in `act_on`, `act_if` and `act_abort`; an unreachable host gets a
  `debug` "<host> does not answer on port <n>: already off" and no error.
- `act_if`: the check before `user_sessions`; `act_abort`: before `shutdown /a`.
- Docs: `meta/mcp.yaml` (actions `on`, `if`, `abort`) and the role README, "a host
  that does not answer counts as already off".

Limits to keep in mind:

- A host that answers the 5 s check and drops during the task (timeout 0, servicing
  shutdown already started) is the separate entry in
  [review-2026-12](review-2026-12.md) (`win_workman_shutdown_timeout: 0`); this
  fix does not cover it.
- "Port closed" also means sshd stopped or a firewall on a host that is on: the role
  cannot tell, and treating it as off is the intended trade-off for a group shutdown.
  Say so in the docs.
- Not for `restart`: restarting a host that is off is a real failure.

Test (project repo, test VMs of `school`):

- one VM shut off: `shutdown`, `shutdown-no_wait`, `shutdown-wait`,
  `shutdown-if-nouser`, `shutdown-abort` all end `ok`/`skipping`, exit code 0,
  with the "already off" message;
- one VM on and one off in the same run (`-l` a group of both): the one on shuts
  down and the wait passes, the one off is skipped, exit code 0;
- `shutdown,<another task>` on a host that is on: the ACL step still runs for the
  second task;
- extend `tests/shutdown_wait.yaml` and `tests/shutdown_if_nouser.yaml` with the
  off-host case.

## `wu-run`: retry paths not exercised on a host

**Priority:** P2 — written in v0.14.0, only part of it seen working  
**Status:** proposed 2026-12-09; re-read 2026-12-15 after `eecea9a`

`run_retry.yaml` retries a failed round when WUA was busy (0x80240016, 0x80240035,
0x8007139F, or a pending reboot) or a download failed (codes in
`roles/wu/vars/main.yaml`). Seen on a VM: the initial `servicing_wait`, a real
0x80240016 while a competing install ran, 0x8007139F gone on the next run, the busy
path (wait, restart, log line) with a real pending reboot.

Not seen yet:

- codes read from System events 20/31 when `win_updates` reports 0
  (`files/update_errors.ps1` has not met a real event);
- a download retry;
- a full run where a retried round is followed by a normal one (merge of
  `not_offered_again`, report line "Tried again").

Since `eecea9a` (v0.22.2) a failed *search* (0x80240438, Windows Update unreachable)
fails `wu-scan` and the optional rounds (`run_optional.yaml` throws without an
HRESULT), so `run_retry` fails the round instead of retrying it. Hence block the
network only once the download has started, or the test hits the search failure.
Whether a transient search failure should be retried like a download is still open.

Test: on a VM from `baseline` with pending updates, start `wu-run`; during the first
round start a competing `UsoClient StartInstall` (busy), or, once downloading, drop
outbound HTTPS with a firewall rule for a minute (download); check `retry_log` and the
report.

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
