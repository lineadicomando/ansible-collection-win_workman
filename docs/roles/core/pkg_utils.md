# pkg_utils — Package workflow and shared toolbox

Internal role, never dispatched to (the parser refuses `pkg_utils-…`). It implements
the standard package actions ([architecture](../../architecture.md#actions)) for
every package role through `tasks_from: pkg_workflow`, and holds the task files other
roles include instead of writing their own PowerShell. Providers:
[architecture](../../architecture.md#providers).

```yaml
# roles/<role>/tasks/main.yaml of a package role
- name: Run package workflow
  ansible.builtin.include_role:
    name: lineadicomando.win_workman.pkg_utils
    tasks_from: pkg_workflow
  vars:
    win_workman_schema: "{{ win_workman_<role>_schema }}"
```

`pkg_workflow` fails on an action outside `win_workman_pkg_actions` (`vars/main.yaml`),
on `usr-*` for a schema without a `usr` block, and on any action but `usr`/`download`
for a schema with only a `usr` block; then it includes `pkg_act_<action>`.

## Package schema

`win_workman_<role>_schema` in `roles/<role>/vars/main.yaml`. Every field but `name`,
`role` and `default_action` is optional.

| Field | Meaning |
|---|---|
| `name` | display name; the default portable directory when none is given |
| `role` | FQCN of the role: hooks are included from it, its last segment names the `usr` policy |
| `default_action` | action of a bare task string (`!!str on`) |
| `package.setup_file` | installer under `win_workman_remote_tmp` (`package.filename` is a fallback); also what `copy`/cleanup handle when `files` is empty |
| `package.setup_dir` | subdirectory of `win_workman_remote_tmp` holding `setup_file` (an extracted archive); removed after the install |
| `package.searchName` | `-like` glob on `DisplayName` in the Uninstall keys (HKLM, WOW6432Node, HKCU of the connecting user); a string |
| `package.version` | target `DisplayVersion`; omitted means `latest` (evergreen URL): `on` compares the installed version with the installer's, see below |
| `package.version_like` | `-like` glob on `DisplayVersion`, default `*`: see below |
| `package.exclusive` | remove the other versions of `searchName` before installing: see below |
| `package.version_file` | executable whose file version, against the installer's version, skips the install: see below |
| `package.provider` | `msi`, `registry` or `portable`; passed to `win_package` on install (absent: `auto`, chosen from the file) and on uninstall (absent: the detected entry's provider; an AppX match makes `off` fail before it closes or runs anything) |
| `package.install_args`, `uninstall_args` | list or string, `win_package` `arguments` |
| `package.expected_return_code` | `win_package` return codes accepted on install |
| `package.product_id` | uninstall by this id instead of the detected one (`detect`: use detection) |
| `package.uninstall_via_helper` | `true`: run the detected `UninstallString` (+ `uninstall_args`) with `Start-Process -Wait` instead of `win_package`; exit codes in `uninstall_valid_rc` (default `[0]`) |
| `package.uninstall_before_upgrade` | uninstall the old version before `on` upgrades, and allow a downgrade; with a portable file without checksum, reinstall at every run |
| `package.cleanup_registry_key` | after uninstall, delete the Uninstall key the uninstaller left behind |
| `package.cleanup_paths` | paths removed after a successful uninstall |
| `package.portable_dir`, `portable_dirs` | install directories under `win_workman_portable_path`; derived otherwise from the `dest_dir` of the files, then from `name` |
| `package.path_dirs` | directories under **`win_workman_portable_path`** added to the machine `PATH` by `on`, removed by `off` |
| `package.bundle_parts`, `bundle_parts_last`, `bundle_cleanup_keys`, `bundle_cache_version_like` | Burn bundle registered per user: see below |
| `package.before_install_ps_script`, `after_install_ps_script`, `before_uninstall_ps_script`, `after_uninstall_ps_script`, `after_copy_ps_script` | inline PowerShell run at that point (install/uninstall ones only when there is something to do) |
| `files[]` | `filename`, `url`, `checksum` (`sha256:…`; without it `download` prints the sha256, and a stored file is fetched again only when the remote one is newer, by `If-Modified-Since`), `validate_certs`, `extract: 7z` (extracted with 7-Zip into `dest_dir`), `dest_dir` |
| `shortcuts[]` | `src` and `dest` (required), `description` (default: the package `name`), `icon` (default: the target's own), `directory` (working directory; default: none), `arguments`: created by `on` and `shortcuts`, removed by `off` |
| `shortcuts_create` | default `true`; `false` keeps `shortcuts` for `off` alone, so that a role whose shortcuts are optional removes those an earlier run created |
| `services[]` | `name` (required), `start_mode` (default: left as it is), `state` (default `started`): those that exist are stopped before an install or uninstall that has work to do (not for portable packages), so locked files get replaced or removed; set to the declared state after `on` |
| `kill_processes` | process names (no `.exe`) force-closed by `on` before installing (after `services` are stopped; not on a noop) and by `off` before uninstalling or deleting a portable package, so a program left open does not keep its files locked; unsaved work is lost |
| `kill_paths` | directories (environment variables expanded on the host): every process whose executable lies under one of them is force-closed with `kill_processes`, whatever its name. For programs that start helpers with many names (`gimp` plug-ins) or servers that share names with other installs (`laragon`: `httpd`, `mysqld`) |
| `usr` | per-user deferred install: [below](#per-user-deferred-install-usr) |

Hooks: a role that passes `win_workman_schema_hooks: {before_install: true, …}` in the
`vars:` of its `pkg_workflow` include (not in `defaults/`, where it would reach the
dependency roles too; keys `before_install`, `after_install`, `before_uninstall`,
`after_uninstall`) gets `roles/<role>/tasks/<hook>.yaml` of `schema.role` included at
that point (`include_tasks.yaml`), only when there is something to install or
uninstall. Only `gcpw` uses them.

`on` classifies the operation as `install`, `upgrade`, `downgrade` or `noop` from the
detected and the target version; a downgrade happens only with
`uninstall_before_upgrade`. Before `win_package` it waits for Windows Installer
(`wait_installer`) and retries return codes in `win_workman_installer_retry_codes`.

### Installer version check (no `version`, `version_file`)

Before installing, `on` reads the version of the copied installer (an MSI's
`ProductVersion`, an EXE's `ProductVersion`) and compares it with what is installed;
same or newer installed skips the install, removes the installer and reports `ok`.
A version that cannot be read on either side installs as usual. It runs in two cases:

- **No `version` pinned** (an evergreen URL: `brave`, `googledrive`, `gcpw`, `chrome`):
  the target is `latest`, which the classification can only call an upgrade, so
  without the check every `on` ran the installer again. Compared with the detected
  `DisplayVersion`; nothing detected installs.
- **`version_file`** (environment variables expanded): browsers such as Chrome install
  the vendor's current MSI while their own updater moves them forward, at times
  leaving no uninstall entry. Then detection finds nothing and the MSI refuses to
  downgrade (Chrome: rc 1603, "a newer version is already installed"). The
  executable's file version is compared instead of the `DisplayVersion` (which is the
  fallback when the file is missing). A program found only this way still has no
  uninstall entry, so `off` cannot remove it (the skip message says so).

The installer is still downloaded and copied at every `on`: its version is known only
from the file.

### One role per major line (`version_like`, `exclusive`)

Some vendors ship every release with the same unversioned `DisplayName` and MSI
`UpgradeCode` (every Node.js MSI is "Node.js"), so two major lines never coexist and a
role per line (`nodejs26`, `nodejs27`) needs:

- `version_like` (`"26.*"`): `info`, `is_present`, `on` and `off` see only matching
  entries, so `nodejs26-off` leaves a Node.js 27 alone.
- `exclusive: true`: `on` first uninstalls every machine-wide entry with the same
  `searchName` and a version outside `version_like` (`pkg_exclusive.yaml`), since the
  MSI refuses to go back to an older major and replaces a newer one only when
  upgrading. Skipped without `version_like` (every version would be "other").

`<role>-on` then means "this major line is on the host", in either direction; two such
roles in one run replace each other at every run.

### Burn bundles registered per user (`bundle_parts`)

A WiX Burn bundle can install its MSIs machine-wide but register the bundle only in
HKCU of the account that ran it: python.org's does, even with `InstallAllUsers=1`
(log: *bundle scope: PerUser, package scope: PerMachine*). Detecting the bundle entry
works only for that account: for anyone else `info` says absent, `on` reinstalls at
every run, `off` finds nothing. Such a schema detects one MSI through `searchName`
(Python: `Python 3.14.* Core Interpreter (64-bit)`) and sets `bundle_parts` to a
`DisplayName` glob matching every part and the bundle (`Python 3.14.* (64-bit)`). `off`
(`bundle_parts_off.yaml`) then:

1. removes with `msiexec /x` every other machine-wide MSI entry matching the glob (and
   `version_like`); the parts matching `bundle_parts_last` (string or list) go after
   the others, in list order;
2. uninstalls the detected MSI, last;
3. removes what Burn would have removed with the bundle: the connecting account's
   bundle registration when it matches the glob (uninstall key, the Package Cache copy
   in `BundleCachePath`, the dependency provider key), the
   `ProgramData\Package Cache\{ProductCode}v<version>` copy of every MSI removed, the
   keys in `bundle_cleanup_keys` with their empty parents (Python writes
   `HKLM:\SOFTWARE\Python\PythonCore\3.x\InstalledFeatures` itself);
4. with `bundle_cache_version_like` (`"3.14.*"`), removes every
   `{ProductCode}v<version>` cache directory whose version matches and whose product is
   gone: an upgrade run by an account that does not own the old registration leaves
   them, since Burn drops them only when upgrading its own related bundle.

The order matters: Python's MSIs find their directory in AppSearch through the
`python.exe` component of the *Executables* MSI, with two `DrLocator` rows naming each
other as parent; once that component is gone the search loops and msiexec dies with a
stack overflow (`0xc00000fd`, rc 1603), leaving the part installed. The Python roles
therefore set `bundle_parts_last` to the Executables MSI (Core Interpreter and
Executables have no AppSearch of their own). Registrations in other profiles are left:
they point at packages already gone.

### Uninstall cleanup

After the uninstall, `off` removes in order: the Uninstall key (`cleanup_registry_key`;
detection then runs again, so the next steps judge the state after it),
`cleanup_paths` (only once the package is no longer detected), then the install
directory (`InstallLocation`, or the uninstaller's folder) when every file left in it,
at any depth, matches `unins*`. Inno Setup cannot delete the `unins000.exe` it runs
from, so every Inno package (`vscode`, `git`, `gimp`, `netbeans`, `winmerge`, `peazip`,
`laragon`) leaves that directory; Laragon keeps its uninstaller in `bin\laragon`, hence
"at any depth". A directory holding anything else is reported and kept; drive roots and
shared system directories are refused. `win_workman_cleanup_uninstaller_dir: false`
keeps the leftovers; a package whose non-empty directory must go uses `cleanup_paths`.

## Toolbox (`tasks_from`)

Files meant for roles to include; inputs go in `vars:` of the `include_role`. The
workflow's own files are not listed: `pkg_act_*`, `pkg_usr_*`, `pkg_workflow`,
`pkg_exclusive`, `bundle_parts_off`, `info`, `kill_declared` (`kill` on
`kill_processes`), `win_extract`, `include_tasks`, `restart_back` and `restart_watch`
(parts of `restart`), `restart_settle_round` (part of `restart_settle`).

| tasks_from | Does | Inputs → output |
|---|---|---|
| `profiles` | list local user profiles (SID `S-1-5-21-*`, non-special: local and AD accounts; Entra ID ones, `S-1-12-1-*`, are not seen, by any per-profile role) | `win_workman_profiles_include` / `_exclude` (name or `DOMAIN\name` globs), `_single` (`true`: the first profile, or `false` when none), `_include_default` (`true`: add the Default profile, `SID` null, `HiveRoot` `HKLM:\ANSIBLE\`, so new users inherit the setting) → `win_workman_profiles` (`SID`, `Name`, `Domain`, `LocalPath`, `HiveRoot`, `HivePath`, `HiveExists`, `HiveMounted`, `Loaded`: hive mounted with an interactive session, …) |
| `logoff` | log off every user session (any WTS state, not session 0 or system accounts) and wait for them to end; fails on timeout | `win_workman_logoff_timeout_seconds` |
| `user_sessions` | list user sessions (any state); fails rather than return a partial list | → `win_workman_user_sessions` (`SessionId`, `UserName`, `State`) |
| `restart` | waits first for servicing a shutdown would wait on (automatic repair, DISM, sfc), then fails without rebooting if it lasts; sends `shutdown /r` (1190: abort and resend; 1115: watch the shutdown in progress); watches the shutdown from the controller, failing when TrustedInstaller holds it (PRESHUTDOWN) and TiWorker uses no CPU; back when the boot time is newer, sshd runs, uptime ≥ 60 s and servicing idle (TrustedInstaller/TiWorker stopped through 20 s, or TiWorker without CPU in 20 s and CBS.log quiet for 2 min), riding out a second reboot of Windows | `win_workman_restart_timeout`, `_servicing_wait`, `_when_busy`, `_shutdown_timeout`, `_stuck_minutes` |
| `pending_restart` | reboot (through `restart`) only when CBS `RebootPending`, WU `RebootRequired`, `PendingFileRenameOperations` or `WinSxS\pending.xml` is set, logging why and the first 20 file operations; `win_workman_pending_restart_check_only: true` only reads; `win_workman_pending_restart_ignore_pfro: true` (`sfc`, `wim-repair`, `wu-run`) does not reboot for `PendingFileRenameOperations` alone | → `win_workman_pending_restart` |
| `restart_settle` | for a host just switched on: wait until ready as after `restart` (uptime ≥ `_settle_uptime` only while a CBS/WU/`pending.xml` flag is set), riding out reboots of Windows, then `restart` while one of those flags is set, at most `_settle_rounds` times; `PendingFileRenameOperations` alone is only reported | `win_workman_restart_settle_timeout` (1800), `_settle_uptime` (180), `_settle_pending` (`restart`; `fail`: fail instead of restarting), `_settle_rounds` (3) |
| `servicing_state` | read-only: whether component servicing is busy (a CBS session open in CBS.log, named with its client: a maintenance pass of CbsTask or Arbiter with its step, deep cleanup and scavenge, or a package installed by Windows Update (UpdateAgentLCU) or DISM; else TiWorker at work for over 2 min with CBS.log written in the last 5; `dism`/`DismHost`/`sfc` running; an automatic repair open: Setup event 1013 with AutomaticallyTriggered and no 1014 after it), why and since when, the pending reboot flags of CBS, and its pending repair flags (`Corrupt`, `AutoRepairNeeded`). A diagnosis, not a gate | → `win_workman_servicing_state.result` (`busy`, `reasons`, `since`, `reboot_pending`, `repair_pending`) |
| `servicing_wait` | wait, reading only, until `servicing_state` is not busy (deep cleanups and installs of Windows Update included), checking every 30 s; does not fail. Used by `wu-run` and `wim-repair` | `win_workman_servicing_wait_timeout` (1800) → `win_workman_servicing_state.result` |
| `kill` | stop processes by name or by directory and wait up to 30 s for them to exit (a process on its way out still holds its files); fails if one is still running | `win_workman_kill_process_name` or `_image_name` (string or list), `_path` (directories: processes whose executable lies under them), `_user_name`, `_force` (default `true`) |
| `services_stop` | stop the services of `win_workman_schema.services` that exist | `win_workman_schema` |
| `detect_sw` | find an installed program in the Uninstall keys (HKLM, WOW6432Node, HKCU), optionally AppX; best match by version, then MSI over registry, machine over user | `win_workman_detect_sw_args: {name_like (string or list), version_like, version_not_like, search_appx}` → `win_workman_detect_sw.result` (`installed`, `id`, `provider`, `display_name`, `display_version`, `install_location`, `uninstall_string`, `scope`, `registry_key`, `match_count`, `results` when > 1) |
| `registry_read` | read one registry value (accepts `HKLM\…` and `HKLM:\…` forms) | `win_workman_winreg_path`, `win_workman_winreg_name` → `win_workman_registry_read.result` (`exists`, `value`, `kind`) |
| `se_read` | read the holders of a user right through `secedit /export` (fails if the export fails) | `win_workman_se_read_right` → `win_workman_se_read.result` |
| `detect_lang` | set `win_workman_detected_lang` from the host locale (`""` when nothing matches) | `win_workman_detect_lang_allowed` (required), `_map` (BCP47 → code); match order: map, `it-IT`→`it_IT`, `it` |
| `download` | fetch `win_workman_schema.files` to `win_workman_storage_path` on the controller, run once, 3 retries | `win_workman_schema` |
| `win_copy` | copy the files (or `setup_file`) to `win_workman_remote_tmp` (portable: `win_workman_portable_path`, honouring `dest_dir`), extract `extract: 7z` entries, run `after_copy_ps_script` | `win_workman_schema` |
| `win_clean_temp` | delete the copied files and `setup_dir` from `win_workman_remote_tmp`; a locked file is reported, not failed | `win_workman_schema` |
| `7zip` | stage `7zr.exe` and 7-Zip Extra (26.00, from GitHub) on the host and run `a`, `e` or `x` | `win_workman_7zip_command`, `_archive_path`, `_source_path`, `win_workman_7zr_url` → `win_workman_7zip` |
| `win_path` | add or remove `portable_path\<dir>` for each `package.path_dirs` in the machine `PATH` | `win_workman_schema`, `win_workman_schema_win_path_state` |
| `shortcuts` | create or remove `win_workman_schema.shortcuts` | `win_workman_schema`, `win_workman_schema_shortcuts_state` |
| `shortcut_cleaner` | delete `.lnk` files in a folder whose target matches a regex and arguments a glob | `win_workman_shortcut_cleaner_path`, `_target_regex`, `_arguments_like` |
| `start_process` | run an executable, check its exit code | `win_workman_exec_path`, `_args` (string or list), `_success_exit_codes` (default `[0]`), `_wait_tree` (default `true`: waits on the job object), `_timeout` (seconds, only with `_wait_tree: false`; default `0`, no limit) → `win_workman_start_process_response` |
| `run_as_system` | run an executable as SYSTEM through a temporary scheduled task, removed afterwards | `win_workman_system_task_exe`, `_name`, `_args`, `_timeout` (180) → `win_workman_run_as_system_result` |
| `wait_installer` | wait until no MSI holds `Global\_MSIExecute`; warns and goes on at timeout | `win_workman_installer_wait_timeout` |
| `remote_tmp` | give the remote temporary directories the ACL below | `win_workman_remote_tmp`, `ansible_remote_tmp` |
| `secure_dir` | make machine-wide directories writable by SYSTEM and Administrators only, optionally readable by Users; a directory with a foreign owner is taken back with its content | `win_workman_secure_dirs` (list of `path`, `users`: `none` or `rx`) |

`start_process` has no caller in the collection today. With `_wait_tree: true`,
`Start-Process -Wait` waits on the job object, i.e. every descendant: bootstrapper
installers and NSIS uninstallers that re-spawn into temp need it, a stray helper hangs
it (Autodesk uninstallers leave their analytics client running). `_wait_tree: false`
waits for the process alone (`-PassThru` + `WaitForExit()`), with `_timeout`.

An `HKCU` setting for every profile, users who never logged on included, as
`wallpaper` and `display_scale` do: `logoff` (forced), `profiles`, select
`Loaded == false and HiveExists == true`, loop `win_regedit` over
`profiles | product(entries)` under each `HiveRoot`.

A role that loads offline hives in its own PowerShell instead pastes
`files/hive.ps1` after its `param()` block (`{{ lookup('ansible.builtin.file',
role_path ~ '/../pkg_utils/files/hive.ps1') }}`, as `scoobe`, `display_scale`,
`visual_effects`, `wallpaper`, `file_copy` and `usr-info` do) and uses
`Mount-WinWorkmanHive` / `Dismount-WinWorkmanHive`: `reg.exe` runs where its stderr
cannot become a terminating error, a hive left under the same name by an earlier run is
unloaded first, the unload retries for 5 s. A hive that still will not unload keeps
`NTUSER.DAT` open and gives its user a temporary profile at the next logon: the caller
fails with `Get-WinWorkmanHiveLeftMessage` (restart the host before that user logs on).

## Variables

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_storage_path` | `$HOME/win_workman_storage` | controller-side installer storage |
| `win_workman_remote_tmp` | `C:\Windows\Temp\ansible` | staging directory on the host |
| `win_workman_portable_path` | `C:\PortableApps` | root of portable packages and of `path_dirs`; `win_copy` gives it `secure_dir` with Users read-only (created in `C:\` it would inherit Modify for Authenticated Users) |
| `win_workman_portable_marker_name` | `.win_workman_source` | marker of a portable install ([providers](../../architecture.md#providers)) |
| `win_workman_tasks` | `[]` | task strings for the dispatcher (its own default) |
| `win_workman_default_lang` | `""` | language of multi-locale roles (`firefox`, `autocadlt2026`) when the task has no token; wins over the host locale (`detect_lang`); empty: host locale, then the role's fallback |
| `win_workman_restart` | `true` | roles may reboot (read by `wu`, `sfc` and `wim`; `restart.yaml` does not check it) |
| `win_workman_restart_timeout` | `600` | seconds `restart` waits for the host after the reboot, until it is ready |
| `win_workman_restart_servicing_wait` | `1800` | seconds `restart` waits, before rebooting, for an automatic repair, DISM or sfc to end |
| `win_workman_restart_when_busy` | `fail` | `force`: reboot without that wait |
| `win_workman_restart_shutdown_timeout` | `1800` | seconds the host may take to go down (updates installed at shutdown) |
| `win_workman_restart_stuck_minutes` | `5` | minutes of TiWorker without CPU, shutdown held at PRESHUTDOWN, before `restart` fails |
| `win_workman_logoff_timeout_seconds` | `300` | seconds `logoff` waits for the sessions to end |
| `win_workman_installer_wait_timeout` | `120` | seconds `wait_installer` waits; TiWorker is not waited for |
| `win_workman_installer_retry_codes` | `[1601, 1618]` | `win_package` codes meaning "installer busy" |
| `win_workman_installer_retries` / `_retry_delay` | `5` / `60` | retries and seconds between them |
| `win_workman_cleanup_uninstaller_dir` | `true` | remove the install directory left with only `unins*` files |
| `win_workman_uninstall_verify` | `true` | `off` fails when detection still finds the package after the uninstall (nothing uninstalled it, or the uninstaller exited and left it) |
| `win_workman_uninstall_settle_seconds` | `60` | seconds `off` waits for the uninstall entry to go before reading again |
| `win_workman_7zr_url` | `https://7-zip.org/a/7zr.exe` | where `7zip` fetches `7zr.exe` into the storage when missing (inline default) |
| `win_workman_usr_path`, `_usr_targets`, `_usr_timeout`, `_usr_apply_timeout`, `_usr_purge_force` | | [per-user install](#variables-of-usr) |

## Remote temporary directory

`win_workman_remote_tmp` stages installers, archives and scripts, and in the lab
inventories it is also `ansible_remote_tmp`. When missing, Ansible creates it readable
by the connecting user alone (owner `ansible_user`, inheritance off), and whatever does
not run as that user then fails there: `become_user: SYSTEM` (the optional updates of
`wu`: `CompileAssemblyFromSource ... path not found`), a SYSTEM scheduled task
(`run_as_system`), the Windows Installer service reading a staged file
(`openssh-update`), another `ansible_user` later.

`remote_tmp.yaml` sets on it, and on `ansible_remote_tmp` when that is another absolute
path: SYSTEM and Administrators full control, inherited, no inheritance from
`C:\Windows\Temp`, nothing else. Users get nothing: installers run as SYSTEM from there,
so a user able to replace one would run code as SYSTEM. The `ansible-moduletmp-*`
directories keep their own ACL, private to the connecting user. Users may create
folders in `C:\Windows\Temp` and own what they create, so a directory whose owner is
not SYSTEM, Administrators, TrustedInstaller or the connecting account is handed to
Administrators, and its content goes back to inheriting (`secure_dir`). The
[dispatcher](dispatcher.md#notes) runs it once per run; roles included without it can
include `tasks_from: remote_tmp` themselves. It reports a change only when the ACL
differed. `win_iso` creates the directory with this ACL during Setup.

## Per-user deferred install (`usr`)

Some software ships only a per-user installer: run by Ansible it lands in the Ansible
user's profile (`%LOCALAPPDATA%\Programs`, HKCU uninstall key), even elevated. The `usr`
action defers the install to each target user's logon. A schema may carry both a
`package` (machine-wide, now) and a `usr` block; `get_role_info` reports them as
`install_scopes`.

```
<schema>-usr-<verb>[-<target>[+<target>…]]
```

| Verb | Effect |
|---|---|
| `on` *(default)* | download, stage the installer, mark the targets `present` |
| `off` | mark the targets `absent`; without targets, every target of the policy |
| `info` | policy, and per profile (or given target) installed version and last agent outcome |
| `apply` | run the agent now in every interactive session and wait for it |
| `purge` | remove the policy and the staged installer; refused while a profile still has the package; no targets; the last purge also removes task, agent and tree |

Targets are account or group names, `DOMAIN\name` or SIDs, joined by `+`; everything
after the verb is rejoined on `-` first, so `zed-usr-on-student-alice+student-bob`
works (`+` cannot occur in an account name, `,` separates tasks in `todo`). Without
targets `on` uses `win_workman_usr_targets`. `on` and `off` merge into the policy:
`zed-usr-on` then `zed-usr-off-student-bob` means every member of `BUILTIN\Users` except
student-bob, who uninstalls at next logon.

Users read and run the tree, never write it, and a tree or parent created first by a
user is taken back (`secure_dir`; the parent only when it is named `win_workman`).

```
C:\ProgramData\win_workman\usr\
├── agent.ps1                     # one agent for every policy
├── policies\<schema>.json        # version, args, sha256, targets by SID and state
└── payload\<schema>\<version>\   # staged installer
```

- **Logon task** `\win_workman\usr-agent`: principal `BUILTIN\Users`, trigger at any
  logon, runs the agent via `conhost.exe --headless` in the user's session, not
  elevated, no stored password. `usr-apply` starts it on demand.
- **Agent**: for each policy that applies, reads the HKCU uninstall key `uninstall_key`,
  then installs (missing or older), does nothing (same or newer: never downgrades,
  since Zed and the like update themselves) or uninstalls (`absent`, waiting for the
  key to go, since Inno and NSIS uninstallers return early). It checks the sha256
  first and records `State`, `Result`, `Changed`, `Version`, `Message`, `Timestamp`
  under `HKCU\Software\win_workman\usr\<schema>`, log in
  `%LOCALAPPDATA%\win_workman\usr-agent.log`.
- **Rules**: targets are resolved to SIDs on the host when the policy is written and
  matched against the user's token; a user entry beats group entries, among groups
  `absent` wins, an unmatched user is left alone. Each entry records its `kind`
  (`user`, `group`, `computer`, `unknown`): check it, a typo can resolve to a group (on
  an Italian Windows `nessuno` is the local group *None*). An unresolvable name fails.
- **ACL**: Users get read and execute only; write access for one user would mean
  running code as all the others.

Why a logon task (measured on Windows 11 25H2): an `S4U` task for another user cannot
be registered (*Access denied* from the Ansible session, from SYSTEM, with the batch
logon right, with the target in Administrators); a `Password` principal works but needs
every password and *Log on as a batch job*, which standard users lack; a group
principal at logon needs neither and covers users created later and domain users who
never logged on. The cost: `usr-on` installs nothing by itself, `usr-info` tells who has
what.

```yaml
win_workman_zed_schema:
  name: Zed
  role: lineadicomando.win_workman.zed      # last segment names the policy
  default_action: usr
  usr:
    setup_file: Zed-x86_64-<version>.exe     # needs a files entry with a sha256
    version: "<version>"
    uninstall_key: "{2DB0DA96-CA55-49BB-AF4F-64AF36A86712}_is1"   # under HKCU\…\Uninstall
    install_args: [/VERYSILENT, /SUPPRESSMSGBOXES, /NORESTART]   # a list: one argument per item,
    uninstall_args: [/VERYSILENT, /SUPPRESSMSGBOXES, /NORESTART] # quoted if it holds a space; a string: the command line as it is
    success_exit_codes: [0]                  # optional
    timeout: 900                             # optional, seconds
  files:
    - filename: Zed-x86_64-<version>.exe
      url: https://…
      checksum: sha256:…
```

Bumping `version` and running `usr-on` again stages the new installer, removes the old
one, and upgrades each user at the next logon. `usr-off` stages nothing: it keeps the
version and payload of the policy already on the host, so the targets still present are
not sent to a payload that was never copied. `usr-apply` with a group among its targets
waits for every logged-on user (membership shows only in each user's token, which the
agent reads); the receipts of the run say who was targeted.

To retire a package: `usr-off`, a logon of each user (or `usr-apply`), `usr-purge`.
Purge first reads every profile as `usr-info` does and fails, removing nothing, while
one has the package, whoever installed it, or its registry hive is locked; the message
names the users and the `usr-off` to run (a copy outside the policy's targets needs its
user named). A host without the policy is left as it is.

### Variables of usr

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_usr_targets` | `[BUILTIN\Users]` | targets of a bare `usr-on` (validated like inline ones) |
| `win_workman_usr_path` | `C:\ProgramData\win_workman\usr` | root of agent, policies, payloads |
| `win_workman_usr_timeout` | `900` | seconds the agent allows an installer or uninstaller |
| `win_workman_usr_apply_timeout` | `900` | seconds `usr-apply` waits in every session |
| `win_workman_usr_purge_force` | `false` | `usr-purge` goes on with copies still installed, and leaves them unmanaged |
