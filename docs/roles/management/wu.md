# wu — Windows Update

Installs updates through `win_updates` (or the Windows Update Agent for optional
updates), pauses and resumes the update schedule, refreshes the Settings page and
resets a stuck Windows Update state. Field observations behind the design:
[notes/wu.md](notes/wu.md).

## Actions

| Action | Does |
|---|---|
| `run` *(default)* | install the updates of a profile or category list in rounds, rebooting between them, then report: [below](#run) |
| `scan` | install nothing; list what Windows Update offers, regular and optional, with classifications (fact `win_workman_wu_scan`: `build`, `pending`, `optional`; an optional driver can show in both). Fails when the search fails (`0x80240438`, Windows Update unreachable) instead of reporting nothing offered |
| `sync_ui` | refresh the Windows Update page of Settings: [below](#sync_ui) |
| `reset` | by hand only: reset a stuck Windows Update state: [below](#reset) |
| `pause[-<n>[-d\|w\|m]]` | pause quality and feature updates; bare: `win_workman_wu_pause_months` + `win_workman_wu_pause_days` |
| `off` | `pause` for `win_workman_wu_default_max_pause_days` days |
| `resume`, `on` | remove the pause (UX timestamps, policy pause status and dates) |
| `max_pause_days[-<n>[-d\|w\|m]]` | without args report `FlightSettingsMaxPauseDays`; with a duration set it (the cap of `pause`/`off`); `0` restores `win_workman_wu_default_max_pause_days` |
| `is_paused` | report whether `PausedQualityStatus` is 1 and the expiry (facts `win_workman_wu_is_paused`, `win_workman_wu_pause_expiry`) |
| `policy_standard` | restore the default policy the removed `ansible_managed` profile changed: WaaSMedicSvc manual with default recovery actions, AU `NoAutoUpdate=0`, `NoAUShutdownOption=0`, `AutoInstallMinorUpdates=1`, `UseWUServer=0`; removes `AUOptions`, `NoAutoRebootWithLoggedOnUsers` and every `ExcludeWUDriversInQualityUpdate` |
| `policy_ansible_managed` | removed: fails, pointing to `pause`/`off` and `policy_standard` |

## Variables

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_wu_pause_days` | `7` | days of a bare `pause`, added to the months |
| `win_workman_wu_pause_months` | `0` | calendar months of a bare `pause` |
| `win_workman_wu_default_max_pause_days` | `35` | duration of `off`; cap when `FlightSettingsMaxPauseDays` is absent; target of `max_pause_days-0` |
| `win_workman_wu_default_profile` | `security` | profile of a bare `run` |
| `win_workman_wu_profiles` | `security`, `full`, `upgrades` | profiles: `categories` (aliases), `skip_optional` (drop `BrowseOnly` updates) |
| `win_workman_wu_categories` | `[]` | replaces the profile's categories |
| `win_workman_restart` | `true` | `run` may reboot |
| `win_workman_wu_reboot_timeout` | `1800` | seconds `run` waits after each restart |
| `win_workman_wu_max_rounds` | `5` | install rounds per `run` |
| `win_workman_wu_retries` | `3` | failed rounds tried again per `run` (Windows at work, download), on top of the rounds; `0`: a failed round fails the host |
| `win_workman_wu_busy_timeout` | `1800` | seconds `run` waits for Windows' own servicing, at the start and before a retry |
| `win_workman_wu_retry_delays` | `[60, 180, 300]` | seconds before each retry of a failed download; the last repeats |
| `win_workman_wu_stall_timeout` | `900` | seconds a download may go without moving a byte before `run` stops it (a failed download, tried again); `0`: no watch |
| `win_workman_wu_optional_timeout` | `7200` | seconds one round of `run-optional-…` may take |
| `win_workman_wu_sync_ui` | `true` | `sync_ui` after a `run` that installed something; a failed refresh there is only reported |
| `win_workman_wu_sync_ui_timeout` | `300` | seconds `sync_ui` waits for the new scan |
| `win_workman_wu_servicing_report` | `true` | read what component servicing did during `run` into the report ([below](#servicing-during-the-run)) |
| `win_workman_wu_servicing_lines` | `60` | lines of that history kept, the newest |
| `win_workman_wu_unpause` | `false` | `resume` before `run`; the host stays unpaused afterwards |

## run

| Task | Installs |
|---|---|
| `wu-run`, `wu` | profile `win_workman_wu_default_profile` |
| `wu-run-security` | security, critical, rollups, definitions; BrowseOnly updates skipped |
| `wu-run-full` | `security` plus updates, drivers, featurepacks, servicepacks, tools, BrowseOnly included |
| `wu-run-upgrades` | feature updates, when offered as a regular install |
| `wu-run-<profile>` | any profile of `win_workman_wu_profiles` |
| `wu-run-cat-<a>[+<b>…]` | exactly these categories, BrowseOnly included |
| `wu-run-optional-<a>[+<b>…]` | these categories among the updates offered as optional: [below](#optional-updates) |

Precedence: a `cat-` selector, then `win_workman_wu_categories`, then the profile.
Feature updates are out of `full` on purpose: an hour and several reboots, and they fail
outright on hosts that do not meet the requirements (legacy BIOS/MBR, no TPM).

Category aliases (task strings cannot carry spaces; `vars/main.yaml`): `security`
(the monthly cumulative), `critical`, `rollups`, `definitions` (Defender), `updates`
(non-security fixes; the preview cumulatives carry it too but only
`wu-run-optional-updates` reaches them), `drivers`, `featurepacks`, `servicepacks`,
`tools`, `upgrades` (feature updates), `application`, `connectors`, `devkits`,
`guidance`.

**Rounds and reboots.** With `win_workman_restart: true` `run` first waits for Windows' own servicing (`pkg_utils`
`servicing_wait`, up to `win_workman_wu_busy_timeout`, not fatal: once a pause has
expired the Update Orchestrator installs updates by itself), then reboots if one is
pending (`pkg_utils` `pending_restart`; not for `PendingFileRenameOperations` alone,
which Windows Update ignores). Each round installs with `reboot: false`; when
Windows asks for a restart, the `pkg_utils` restart follows (waiting for servicing to be
idle, up to `win_workman_wu_reboot_timeout`, riding out the extra reboot Windows may make
on its own after a cumulative) and a new round searches again, so updates unlocked by a
reboot (servicing stack, then cumulative) go in the same run. A round that needs no
restart ends the run (WUA offers some updates, such as the Windows Security platform, at
every search); `win_workman_wu_max_rounds` caps them. With `win_workman_restart: false`
nothing reboots, `run` does not wait for that servicing, one round runs, and the report says whether a reboot is still required.

**Failed rounds tried again**, at most `win_workman_wu_retries` times on top of the
rounds, only when every failed update has a code of one family (`vars/main.yaml`):

- *Windows at work* (`0x80240016`, `0x80240035`, `0x8007139F`, or `win_updates` finding a
  reboot pending that was not there at the start): wait for servicing to be idle (up to
  `win_workman_wu_busy_timeout`), restart if a reboot is pending, run the round again;
- *download* (`0x8024401C`, `0x80244022`, `0x8024402F`, `0x80072EE2`, `0x80072EFD`,
  `0x80072EFE`): wait `win_workman_wu_retry_delays`, run the round again.

**Stalled downloads.** The Windows Update Agent never times a download out: when the
connection drops halfway, Delivery Optimization keeps its jobs Downloading or Paused
with no error, and `win_updates` (or a plain `Download()`) waits for ever. Each round
therefore downloads first, as SYSTEM, in a child process watched by
`files/download.ps1`: when neither the bytes of the Delivery Optimization jobs nor the
size of `SoftwareDistribution\Download` change for `win_workman_wu_stall_timeout`
seconds, the child is stopped and the round fails with `0x80072EE2`, a *download*
failure, tried again as above (`Tried again: round 1: download stalled (0x80072EE2)`).
The engine of the round then finds the updates on disk and only installs them. The
watch starts once the search is over; a search that hangs is not timed.

Any other failure fails the host. The report says `Tried again: round 1: Windows was
installing updates itself (0x80240016, 0x80240035), restarted`; an update that failed in
a retried round and was not offered afterwards is listed `[not offered again after the
retry]`, not as a failure. When WUA refuses a whole call, `win_updates` reports `0` per
update: the code is read from the System event log (WindowsUpdateClient 20 for an
install, 31 for a download) and shown as `[failed 0x80240016]`.

On Wi-Fi keep the run to a few hosts at a time (forks 5–8): every host downloads the
same cumulative at the same moment.

**Updates not applied.** WUA can report an update as installed, restart needed, although
its install was refused. After each restart `run` compares build and install date with
those before, and when nothing moved:

- a feature update of that round is marked as failed at once;
- any other update is marked when the next round only installs the same ones again and
  asks for another restart (definitions, offered at every search, do not count).

The run then stops without restarting again, the updates appear as `[failed …] reported
installed, not applied` and the host fails. For a feature update the HRESULT and the hard
blocks come from Windows Setup's logs (`C:\$WINDOWS.~BT\Sources\Panther`: `setuperr.log`,
`CompatData_*.xml`), e.g. `Setup_HostIsNewer` when the host was moved to a release newer
than the image. Not checked with `win_workman_restart: false`.

**Report.** `win_updates` reports `ok` both when nothing was found and when a reboot
finished installing updates Windows had staged, so each host prints:

```
Selection: profile security (Security Updates, Critical Updates, Update Rollups, Definition Updates), optional updates skipped
Build: 25H2 26200.9309 -> 26200.9457
Updates: 2 found, 1 installed, 1 failed
[installed] 2026-09 Cumulative Update (KB5129195)
[failed 0x80240020] ... - WU_E_NO_INTERACTIVE_USER
Pause had expired before the run: Windows may have installed updates on its own
```

Fact `win_workman_wu_report`: `build_before`, `build_after`, `found`, `installed`,
`failed`, `reboot_required`, `reboots`, `rounds`, `rounds_exhausted`, `retry_log`,
`updates`, `filtered`, `servicing`, `servicing_omitted`, `deep_cleanups`. It is printed
even when the install fails; the host fails when single updates fail although
`win_updates` succeeded.

#### Servicing during the run

A round that fails with `0x80240016` may have met Windows at work: installing a
cumulative on its own, or removing packages from the store in a deep cleanup (both
seen in a lab). At the end of `run` the report reads what component servicing did since
the run started, with the reader of [`wim-history`](system-tools.md#wim) (`pkg_utils`
`cbs_history`): package sessions and their result, maintenance passes and deep
cleanups, startup processing, restarts with the process that asked, Setup events,
store checks. The run's own installs and restarts are there too: the Update
Orchestrator and `win_updates` both install through the client `UpdateAgentLCU`, so the
lines do not say who started an install; the times, set against the rounds, do.

The lines (`servicing`, at most `win_workman_wu_servicing_lines`) are printed under
`Servicing during the run` only when they can explain something: a round failed or was
tried again, or a deep cleanup removed packages. A deep cleanup is never the run's
doing, and adds:

```
Windows removed packages from the store during the run (79 pruned, 73 removed, 80 distinct package(s) in 1 deep cleanup(s)): run wim-scan
```

`deep_cleanups` keeps start, end and counts of each; `wim-history` lists the packages by
build. A failed read only adds `Servicing history not read: …`.
`win_workman_wu_servicing_report: false` skips it.

### Optional updates

Windows Update publishes some updates with `DeploymentAction=OptionalInstallation`
(Settings shows a banner waiting for the user): the monthly non-security **preview**
cumulative (`Updates`), some **feature updates** (`Upgrades`, e.g. 26H2 on 25H2), optional
**drivers**. No profile or `cat-` reaches them: `win_updates` searches with the fixed
query `IsInstalled = 0`, which implies `DeploymentAction='Installation'`, so they show
neither as found nor as filtered, and `wu-run-upgrades` reports `0 found`. No option of
`win_updates` changes the query; `skip_optional` is about `BrowseOnly`, which these are
not. `TargetReleaseVersion` does not help: it hid the feature update from both searches.

`wu-run-optional-<category>` searches with `DeploymentAction='OptionalInstallation'`,
keeps the listed classifications, and downloads and installs through the Windows Update
Agent as SYSTEM (become, async up to `win_workman_wu_optional_timeout`): the agent
refuses both from a network logon. Rounds, restarts and report as above; the optional
updates left out are listed under "Filtered out". A failed search (`0x80240438`) fails
the round, not retried, instead of reading as `0 found`. A category is required (the set
mixes feature updates and drivers). `wu-run-optional-upgrades` stops at the feature
update, keeping the revision: chain `wu-run` for the cumulative of the new release, or
use `wu-run-optional-upgrades+updates`.

SYSTEM runs the become wrapper in `ansible_remote_tmp`, which needs the ACL the
dispatcher sets ([pkg_utils](../core/pkg_utils.md#remote-temporary-directory)); with
Ansible's default ACL the wrapper failed with `CompileAssemblyFromSource ... path not
found`.

## sync_ui

Settings reads the Update Orchestrator store (`C:\ProgramData\USOPrivate\UpdateStore`),
not the Windows Update Agent `run` installs through, and that store changes only with an
orchestrator scan: after a `run` the page may still offer an installed update, or show it
failed. `wu-sync_ui` runs `UsoClient StartInteractiveScan` in the logged-on user's session
through a temporary scheduled task and waits up to `win_workman_wu_sync_ui_timeout` for a
newer `LastSearchSuccessDate`; `StartScan` from SSH or SYSTEM and the *Schedule Scan*
task record no scan. With nobody logged on the host is skipped (the next automatic scan
fixes the store). Fact `win_workman_wu_sync_ui_result`: `user`, `before`, `after`, `synced`,
`skipped`, `message`; the stand-alone action fails when no new scan shows up.

## reset

For a state wrong in itself, not a lagging page: history entries left in progress with
`0x80242014`, a reboot asked at every logon that changes nothing, a "versione di
ripristino" of an older release offered (seen after a cumulative installed by hand with
DISM).

It refuses while `TiWorker` runs (`Microsoft.Update.Installer.IsBusy` cannot be read
from a network logon: `E_ACCESSDENIED`). Otherwise it closes Settings (it holds the
store open), stops `wuauserv`, `bits`, `cryptsvc`, `usosvc` (again before each rename:
`wuauserv` and `usosvc` are trigger-started), renames `SoftwareDistribution`,
`System32\catroot2` and `USOPrivate\UpdateStore` with `.wu-reset-<stamp>` (kept as a way
back; copies of an earlier reset deleted), deletes `RebootRequired` (read first:
`wuauserv` drops it when it stops), starts the services whatever happened, then runs
`sync_ui` (not fatal) and `scan`. Fact `win_workman_wu_reset`: `stamp`, `renamed`,
`removed_backups`, `reboot_required_cleared`, `services`. It loses the download cache
and the history in Settings, so `run` never calls it.

## Pause durations and the 35-day limit

| Suffix | `pause` | `max_pause_days` |
|---|---|---|
| none, `d`, `day`, `days` | days | days |
| `w`, `week`, `weeks` | weeks | weeks × 7 |
| `m`, `month`, `months` | calendar months | months × 31 days |

`pause` computes the end on the host in local time, from now to the same time of day:
`wu-pause-1-m` on 10 November ends on 10 December, on 31 January at the end of February.
A pause longer than `FlightSettingsMaxPauseDays` (absent:
`win_workman_wu_default_max_pause_days`) is shortened to it, with a message; a month
counts 31 days in the cap, so `max_pause_days-6-m` never shortens a later `pause-6-m`.

On 25H2/26H2 the Settings date picker stops at 35 days whatever
`FlightSettingsMaxPauseDays` says (it follows the `SetMaxPauseDays` policy, 1–35), but a
longer pause written by the role is accepted and shown, and "Riprendi aggiornamenti"
works. So `max_pause_days` only caps this role's `pause`/`off`, and only the role can
pause beyond 35 days:

```yaml
win_workman_tasks:
  - wu-max_pause_days-6-m   # cap: 186 days
  - wu-pause-6-m            # until the same day, six months from today
```

## Notes

- "Windows Update offers the release the host already runs" in the report of a run that
  found nothing: the filtered feature update is a repair install, which Windows Update
  proposes when the component store is corrupted. Run `wim-scan`.
