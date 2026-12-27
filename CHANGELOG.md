# Changelog

Releases are the `v*` tags (`tools/release.sh`); what each contains:
`git log --oneline <previous-tag>..<tag>`. Only what a user must act on is noted here.

## Upgrade notes

- **v0.50.0** — `<schema>-usr-purge` fails, removing nothing, while a profile still has
  the package (or cannot be read), instead of leaving its copy unmanaged: run `usr-off`
  and let each user log on (or `usr-apply`) first. `win_workman_usr_purge_force: true`
  restores the old behaviour.

- **v0.46.0** — `winfsp-on` installs the VirtIO guest tools and starts `VirtioFsSvc`
  only on a VirtIO guest (a PCI device of vendor `1AF4`: KVM/QEMU, Proxmox); on other
  hosts it installs WinFsp alone. `win_workman_winfsp_virtio_guest: true` restores the
  old behaviour on a host the detection misses.

- **v0.45.0** — `googledrive-on` with `win_workman_googledrive_auto_start: false`
  removes the `HKLM\Software\Google\DriveFS` `AutoStartOnLogin` value an earlier
  `on` wrote, instead of leaving it at 1: Drive starts at logon as its own setting
  says. Set the variable back to `true` where the start at logon is wanted.

- **v0.41.0** — the `secure_ssh` role, deprecated since v0.7.0, is gone: `secure_ssh`
  and `secure_ssh-on` now fail as an unknown role; use `openssh-harden`, and
  `openssh-unharden` for `secure_ssh-off`, in templates, surveys and task lists. The
  `win_workman_secure_ssh_*` variables are no longer read as fallbacks: rename them to
  `win_workman_openssh_*` (`manage_authorized_keys`, `enable_pubkey_auth`,
  `disable_password_auth`, `manage_allow_users`), or an inventory that set one to
  `false` gets the default `true` at the next `openssh-harden`. The Fleet catalog has a
  new file, `roles-maintenance.md` (`wu`, `wim`, `uup_wim`, `win_iso`, `chkdsk`, `sfc`,
  `optimize`, `sysinfo`), out of `roles-management.md`.

- **v0.40.0** — `file_copy-pull` fetches a directory holding more than
  `win_workman_file_copy_pull_archive_above` files (20) as one zip, extracted on the
  controller where the one-by-one fetch would put the files: same result, one transfer
  instead of about 6 s per file. Only items without `archive` switch: `archive: true`
  still keeps `<name>.zip`, `archive: false` always fetches one by one;
  `win_workman_file_copy_pull_archive_above: 0` restores the old behaviour. A zip
  path has no second try after a dropped connection.

- **v0.39.0** — `optimize` skips a drive Windows is already optimizing (the
  `ScheduledDefrag` task of the automatic maintenance, or a `defrag.exe` on it) instead
  of failing the host: the drive is neither failed nor changed, the reason is in the
  output and in the new fact `win_workman_optimize_report`. Hosts that failed
  maintenance rounds with "Another volume optimization operation is currently in
  progress" now pass. `win_workman_optimize_when_busy: wait` (up to
  `win_workman_optimize_wait_timeout`, 1800 s) or `fail` (the old outcome, with the
  reason) change it. A failed `Optimize-Volume` now shows its StorageWMI code.

- **v0.38.0** — the `wu-run` report reads what component servicing did during the run
  (`pkg_utils` `cbs_history`, a few seconds) and prints it when a round failed or was
  tried again; when Windows ran a deep cleanup meanwhile it adds `Windows removed
  packages from the store during the run (…): run wim-scan`. New keys of
  `win_workman_wu_report`: `servicing`, `servicing_omitted`, `deep_cleanups`.
  `win_workman_wu_servicing_report: false` skips the read.

- **v0.35.0** — Actions on users' data are named object then verb, as
  `vlc-history-off` already was: `chrome-rm-profile`, `edge-rm-profile`,
  `firefox-rm-profile` → `*-profile-rm`; `vlc-rm-history` → `vlc-history-rm`;
  `libreoffice-rm_data` → `libreoffice-data-rm`; `wallpaper-clear_history` →
  `wallpaper-history-rm`. The old names are gone: update inventories and jobs that
  use them. What the actions do is unchanged.

- **v0.33.0** — `libreoffice-on` now also turns off LibreOffice's own updates (the
  check and the MAR updater whose `updater.exe` asks users for admin credentials):
  locked policies under `HKLM\SOFTWARE\Policies\LibreOffice`, Maintenance Service
  disabled. On hosts already installed, the next `libreoffice` run applies it; or run
  `libreoffice-noupdate`. `win_workman_libreoffice_noupdate: false` keeps the old
  behaviour.

- **v0.32.1** — `file_copy-pull` tries the files that did not arrive again once the
  host answers (`win_workman_file_copy_pull_retry_timeout`, 300 s) and **fails the host**
  on those still missing, listed; it used to end with them silently lost. One `fetch`
  per file is slow (seconds each): use `archive` for hundreds of files.
  v0.32.0 adds `wim-history` (read only), nothing to act on.

- **v0.31.0** — `pkg_utils` `servicing_state` names the CBS session at work (a
  maintenance pass of CbsTask or Arbiter, with the deep cleanup and the scavenge, or a
  package installed by Windows Update or DISM) and counts it as busy even with a
  TiWorker younger than 2 minutes: `wu-run` (busy retry), `wim-repair` and every
  `servicing_wait` now also wait for those, within their timeouts. The result gains
  `repair_pending` (CBS `Corrupt`, `AutoRepairNeeded`). The probe reads up to 64 MB of
  CBS.log backwards: about 1 s during a deep cleanup, up to ~3 s during a cumulative.

- **v0.30.0** — `wu-run` downloads the updates of each round before installing them,
  as SYSTEM, and stops a download that moves no byte for `win_workman_wu_stall_timeout`
  seconds (default 900): the round then fails with `0x80072EE2` and is tried again,
  where it used to wait for ever on a connection dropped halfway. Each round searches
  once more for this. `win_workman_wu_stall_timeout: 0` restores the old path.

- **v0.29.0** — `display_scale-set-100` writes `Win8DpiScaling=1` like the other
  percentages: 100% also where the panel recommends more, and the Scale dropdown of
  Settings is greyed out as for any other value. For the recommended scale run
  `display_scale-reset`.
  `win_workman_default_lang` is empty by default (was `en_US`) and, set in the
  inventory, now wins over the host locale in `firefox` and `autocadlt2026`;
  `pkg_utils` `detect_lang` writes `win_workman_detected_lang` instead.
  `seb-config_key` prints the real SEB Config Key (the SHA-256 of the file printed
  before never matched): a key registered in Moodle from it must be replaced.
- **v0.28.0** — `autocadlt2026-off` fails when AutoCAD LT 2026 is detected but no
  ODIS bundle manifest of a known locale exists, or when it is still registered after
  the uninstall (it used to report ok); 3010 counts as success. The locale removed is
  the one whose manifest is on disk, no longer only the one of the best uninstall entry.
- **v0.27.0** — `galene`: the default `win_workman_galene_master_host` is the one
  host of `teachers` sharing a lab group with the client (else the only teacher), no
  longer the first teacher of the inventory; the master writes tokens only for the
  clients whose master it is, and a client outside `win_workman_galene_clients_group`
  fails. With several labs, run `galene-on-master` again on each teacher. Set
  `win_workman_galene_master_host` in the inventory, not as a play variable. `wu-sync_ui`
  leaves its result in `win_workman_wu_sync_ui_result` (it overwrote the boolean
  `win_workman_wu_sync_ui`). `file_copy-pull` writes a local and a domain account of
  the same name to `name.DOMAIN` folders. `win_iso` `wipe_disk: true` is for UEFI PCs
  only (as before; now documented).
- **v0.25.0** — SSH only: the dispatcher refuses `ansible_connection` other than `ssh`
  (WinRM and PSRP were never tested and are no longer supported). The port watched by
  `restart`, `shutdown` and `wol` is `ansible_port`, else 22.
- **v0.24.0** — `autologon-on` has no default account: set `win_workman_autologon_user`
  and `win_workman_autologon_password` (it used to take `ansible_user` and
  `ansible_password`). An account that administers the host is refused unless
  `win_workman_autologon_allow_admin: true`. `openssh-harden`/`unharden` over SSH arm a
  rollback before restarting `sshd` and fail, with the host restoring its previous
  `sshd_config` by itself, when Ansible cannot connect again. A package `off` fails
  when the package is still detected after the uninstall (it used to report ok);
  `win_workman_uninstall_verify: false` turns the check off.
- **v0.23.0** — A task with an empty part (`chrome--off`,
  `chrome-`) now fails instead of running the role's default action. Portable packages
  (`C:\PortableApps`), the `usr` tree and the remote temporary directory are made
  writable by SYSTEM and Administrators only (Users read and run): a portable program
  that wrote into its own directory as a user no longer can; a directory first created
  by a user is taken back with its content. `sfc-on`, `wim-repair` and `wu-run` no
  longer restart for `PendingFileRenameOperations` alone (`restart-if-pending` still
  does). `shutdown-on` aborts a shutdown or reboot already scheduled and sends its own.
  `chrome`/`edge`/`firefox` `privacy-off` keep the policies others set in their keys.
- **v0.22.0** — `restart-settle` no longer restarts a host whose only pending reboot
  is `PendingFileRenameOperations`: it reports it, and the workflow's last `restart`
  (or `restart-if-pending`) consumes it. `win_workman_restart_settle_uptime` (180 s)
  applies only while CBS `RebootPending`, WU `RebootRequired` or
  `WinSxS\pending.xml` is set; without them the host is ready once servicing is idle.
- **v0.21.0** — `w32time` checks a domain member's DC before using it. In `auto`, a
  member whose DC is not found (its DNS servers are not the domain's) or refuses its
  computer account keeps its time source and fails with the new verdicts
  `dc_not_found` or `secure_channel` (it used to switch to the domain hierarchy and
  fail with `dc_no_ntp`). `win_workman_w32time_domain_fallback: ntp` gives such a host
  with no working source the NTP servers.
- **v0.18.0** — `restart`, and every role rebooting through it (`wu-run`, `sfc`,
  `wim-repair`, `autologon`, `gcpw`), no longer uses `win_reboot`. Before rebooting it
  waits up to `win_workman_restart_servicing_wait` (1800 s) for an automatic repair,
  DISM or sfc to end, and fails the host without rebooting if they last
  (`win_workman_restart_when_busy: force` reboots anyway). It watches the shutdown
  from the controller and fails a host whose shutdown servicing holds (TiWorker
  without CPU for `win_workman_restart_stuck_minutes`, 5) or that is still up after
  `win_workman_restart_shutdown_timeout` (1800 s), instead of waiting up to twice
  `win_workman_restart_timeout`; a raised `win_workman_restart_timeout` still applies
  to the wait after the reboot. `shutdown` accepts a shutdown already in progress
  (1115).
- **v0.17.0** — `wim-repair` waits up to `win_workman_wim_repair_servicing_wait`
  (1800 s) for Windows to finish servicing the component store on its own (automatic
  repair, update install, DISM or sfc) before it restarts or repairs; still busy then,
  it fails the host with the reasons and repairs nothing (`0`: old behaviour). The
  repair fails after `win_workman_wim_repair_timeout` (5400 s; `0`: no limit), saying
  what servicing was doing; DISM is not stopped.
- **v0.15.0** — package roles force-close the programs in the new schema field
  `kill_processes` before an install (not when there is nothing to install) and before
  `off`; unsaved work is lost. Newly closed: Veyon Master and Configurator, Firefox;
  Chrome now also before an install, Edge and Firefox also before `off`. Update these
  roles when nobody is using the program.
- **v0.14.0** — `sfc` fails a host whose scan has not finished after
  `win_workman_sfc_timeout` (3600 s; `0`: old unbounded wait), saying what component
  servicing was doing, and restarts a host that needs it to complete a repair also
  when sfc failed on other files. `wu-run` waits for Windows to finish its own
  servicing before its first restart, and retries a failed round (up to
  `win_workman_wu_retries`, 3; `0`: old behaviour) when Windows was installing the
  same updates or a download timed out.
- **v0.13.0** — `wim-scan` and `wim-check` fail a host whose DISM call has not
  finished after `win_workman_wim_timeout` (2700 s; `0`: old unbounded wait), saying
  what component servicing was doing. `wim-repair` first restarts a host with a
  pending reboot, as `sfc` does; `win_workman_restart: false` avoids it.
- **v0.11.1** — over SSH, set `ServerAliveInterval` in `ansible_ssh_common_args`
  (e.g. `-o ServerAliveInterval=15 -o ServerAliveCountMax=4`): without it a reboot
  could leave `restart`, `wu-run` or `sfc` waiting forever on a dropped connection.
  `restart` now gives up on such a hang after twice `win_workman_restart_timeout` plus
  two minutes and checks the host again on a new connection.
- **v0.10.1** — an `openssh-harden` or `openssh-unharden` that failed with
  "'ansible_user' is undefined" (`--user` with an inventory that does not define it)
  had already taken the managed directives out of the `Match` blocks: run it again on
  those hosts. `AllowUsers` now names the account of `--user`.
- **v0.9.4** — `galene` no longer writes its access tokens to the run logs; those
  already logged stay valid: change them once (`docs/roles/catalog/galene.md`,
  *Access tokens*). `sfc` may restart the host after the scan too
  (`win_workman_restart: false` avoids it), and `wu-run` fails a host when an update
  reported as installed was not applied.
- **v0.7.0** — `secure_ssh` became a deprecated alias of `openssh-harden` /
  `openssh-unharden`. Hosts hardened by `secure_ssh` need one `openssh-harden`: the
  old role never restarted sshd (so `PasswordAuthentication no` waited for the next
  reboot) and put `AllowUsers` inside `Match Group administrators`.
