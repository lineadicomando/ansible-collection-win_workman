# Management roles of win_workman

The system, sessions, updates, maintenance. Written by tools/fleet_skills.py from roles/*/meta/mcp.yaml: do not edit by hand.

### autocadlt2023: AutoCAD LT 2023

- `autocadlt2023-off`: Uninstall AutoCAD LT 2023 (any locale)
Notes: Removal-only role: "off" is the only supported action and must be spelled out (autocadlt2023-off); win_workman never installs AutoCAD LT 2023. Use it before autocadlt2026, which installs side by side and does not replace older versions. By default the shared Autodesk stack (AdODIS, Access, CER, Identity Manager, AdSSO, Genuine Service) is left in place, because newer releases reuse it. autocadlt2023-off-full additionally clears what is left of the 2023 product family - the Material Library 2023 packages, the emptied install directory and the ACDLT2023 licensing logs - and still does not touch the shared stack.

### autologon: Windows Autologon

- `autologon-on`: Enable automatic logon with specified credentials
- `autologon-off`: Disable automatic logon and clear stored credentials
Variables:
- `win_workman_autologon_user` str: Account for autologon (user or DOMAIN\user); required
- `win_workman_autologon_password` str: Password of the account (vault it)
- `win_workman_autologon_allow_admin` bool (default `False`): Allow an account that is an administrator of the host (refused otherwise)
- `win_workman_autologon_restart` bool (default `False`): Restart the host after on/off, only when something changed
Notes: The password is stored as the LSA secret DefaultPassword, decryptable by any administrator of the host. Use a dedicated account and a vaulted password.

### autoshutdown: Automatic Shutdown

- `autoshutdown-on`: Create or update the scheduled task that shuts the host down at the times in win_workman_autoshutdown_schedule (default action). A time passed as task argument, HHMM, means that time on every day and wins over the variable, e.g. autoshutdown-on-1830
- `autoshutdown-off`: Remove the scheduled task
- `autoshutdown-info`: Report the scheduled times, the task state and its last outcome without changing anything
Variables:
- `win_workman_autoshutdown_schedule` str (default `18:30`): A quoted "HH:MM" time for every day, or a list of entries, each a time or a mapping {time: "HH:MM", days: [monday, ...]}; an entry without days applies to every day, a day in no entry has no shutdown. Host local time
- `win_workman_autoshutdown_warning` int (default `60`): Seconds of warning shown to the logged-on user before the shutdown; 0 shuts down at once
- `win_workman_autoshutdown_message` str (default `Spegnimento automatico programmato: salvare il lavoro.`): Text of the warning shown to the logged-on user
- `win_workman_autoshutdown_mode` str (default `always`): always shuts down whoever is logged on. nouser (only when no user session is open) is reserved and not implemented yet: it fails validation
- `win_workman_autoshutdown_task_path` str (default `\win_workman`): Task Scheduler folder of the task, starting with a backslash
- `win_workman_autoshutdown_task_name` str (default `AutoShutdown`): Name of the scheduled task
Notes: Does not install software and does not shut down anything when run: it leaves a scheduled task on the host, which then shuts down on its own with no controller involved. To shut hosts down now use the shutdown role. Per-lab times belong in the inventory group_vars. off removes only the task with the current name and path, so run autoshutdown-off before changing either. During the warning a logged-on user can normally cancel with 'shutdown /a'. A host that was off at the scheduled time does not shut down at the next boot.

### chkdsk: Check Disk (chkdsk)

- `chkdsk-on`: Run an online scan (chkdsk /scan) on target volumes and report the outcome
- `chkdsk-fix`: Schedule the offline repair that chkdsk-on asks for (Repair-Volume -SpotFix) at the next boot, only on volumes that need it (dirty or not Healthy, as the scan leaves them). Arguments, in any order: restart (chkdsk-fix-restart) restarts the host, then scans again; force schedules a full check on a healthy volume too
- `chkdsk-cancel`: Remove the boot-time check scheduled on target volumes from BootExecute; a volume left dirty is still checked at boot
Variables:
- `win_workman_chkdsk_volumes` list (default `['C']`): Drive letters to scan, repair or cancel
- `win_workman_chkdsk_fix_countdown` int (default `0`): fix: seconds autochk offers to cancel the scheduled check at boot (AutoChkTimeout); 0 asks nothing, so nobody at the PC can skip it
- `win_workman_chkdsk_fix_restart_timeout` int (default `3600`): fix-restart: seconds to wait for the host after the restart (the repair runs before sshd)
Notes: The scan runs at once with the volume in use: no restart, and nothing is scheduled for the next boot. Errors it can fix are repaired online and the task reports changed. The exit code is a Volume.RepairStatus value (5 = fixed online, 13 = needs an offline scan and fix), cross-checked against the volume's dirty bit and health; Repair-Volume -Scan decides only an unknown code or a contradiction. The task fails only when an offline repair is still needed (chkdsk /spotfix or /f), with a msg naming the volume, the status and the files involved: chkdsk-fix-restart repairs them at boot.

### display_scale: Display Scaling

- `display_scale-set`: Apply a display scale percentage (default action). The percentage can be passed as task argument, e.g. display_scale-set-150
- `display_scale-reset`: Restore the scale recommended by the display driver
- `display_scale-on`: Alias for 'set' — applies win_workman_display_scale_percent
- `display_scale-off`: Alias for 'reset'
- `display_scale-info`: Report the scale configured in every user profile without changing it
Variables:
- `win_workman_display_scale_percent` int (default `100`): Scale percentage applied when no argument is given. Supported values: 100, 125, 150, 175, 200, 225, 250, 300, 350, 400
- `win_workman_display_scale_profiles_include_default` bool (default `True`): Apply the scale to the default user profile (new user template)
- `win_workman_display_scale_clear_per_monitor` bool (default `True`): Remove per-monitor overrides (PerMonitorSettings) so the global scale takes effect on every display
Notes: The scale is a per-user setting written into each profile hive, so it applies at the next logon. Profiles of users currently logged in are skipped: the action forces a logoff first. A reboot is not required. win_workman_profiles_include / win_workman_profiles_exclude (name or DOMAIN\name globs) narrow the profiles set and reset write.

### domain: Active Directory Domain Membership

- `domain-status`: Report whether the host is joined to a domain or in a workgroup, and which (default, read-only)
- `domain-join`: Join the domain win_workman_domain_name, after pointing DNS at win_workman_domain_dns_servers
- `domain-leave`: Leave the domain for the workgroup win_workman_domain_workgroup (the computer account is disabled, not deleted)
- `domain-on`: Alias for join
- `domain-off`: Alias for leave
Variables:
- `win_workman_domain_name` str: DNS name of the AD domain, e.g. example.com (required by join and leave)
- `win_workman_domain_admin_user` str (default `Administrator`): Domain account that joins the computer, or disables its account on leave (used as user@win_workman_domain_name)
- `win_workman_domain_admin_password` str: Password of the domain account; a secret, from a vault-encrypted variable (required by join and leave)
- `win_workman_domain_dns_servers` list (default `[]`): DNS servers set on every adapter before joining (the domain controllers); empty leaves the adapters as they are
- `win_workman_domain_workgroup` str (default `WORKGROUP`): Workgroup the host moves to on leave
- `win_workman_domain_reboot` bool (default `True`): Reboot the host when join or leave requires it
- `win_workman_domain_set_fact` bool (default `True`): status: publish the result as the win_workman_domain_status fact (hostname, part_of_domain, domain, workgroup)
Notes: Join and leave use microsoft.ad.membership and reboot the host when needed. Pass win_workman_domain_admin_password as a secret, never in extra_vars.

### file_copy: File Copy

- `file_copy-push`: Copy files and folders from the controller to the host (default action). Idempotent: files equal to the controller copy are not sent again.
- `file_copy-pull`: Fetch files and folders from the host into win_workman_file_copy_pull_root/<dest>/<host>/[<profile>/]. A source missing on a host is reported, not an error.
- `file_copy-status`: Compare every destination with the controller copy (size and SHA1) and report match, differ or missing. Changes nothing.
- `file_copy-remove`: Delete from the host what push created. A destination relative to a profile folder is removed too once empty, never the profile folder itself; an absolute destination always stays. Reads the controller source to know what to delete.
- `file_copy-on`: Alias for push
- `file_copy-off`: Alias for remove
Variables:
- `win_workman_file_copy_items` list (default `[]`): The items, each a dict. src: for push a path relative to win_workman_file_copy_root, a trailing / copies the contents of a directory; for pull a host path. dest: for push the host folder that receives src; for pull a controller subfolder of the pull root. profile: a profile name, a list, a wildcard or "all"; when set, the host path is relative to that user's folder. folder: desktop (default), documents, downloads, pictures, music, videos or profile (the profile root); the folder is read from the profile, so OneDrive redirection is followed. include_default: also the Default profile, for users created later. archive: transfer a directory as a single zip.
- `win_workman_file_copy_root` str (default `{{ win_workman_storage_path }}/file_copy`): Controller folder push sources are relative to. A src that leaves it (absolute path, '..', symbolic link) fails the run.
- `win_workman_file_copy_pull_root` str (default `{{ win_workman_storage_path }}/file_copy_pull`): Controller folder pull writes to
- `win_workman_file_copy_pull_retry_timeout` int (default `300`): pull: seconds to wait for a host that dropped its connection during the fetch; the files that did not arrive are then tried once more, and those still missing are listed and fail the host.
- `win_workman_file_copy_pull_archive_above` int (default `20`): pull: a directory item without archive holding more files than this travels as one zip, extracted on the controller into the same place as the one-by-one fetch (about 6 s per file). archive true keeps the zip, archive false always fetches one by one; 0 turns the switch off.
- `win_workman_file_copy_profiles_exclude` list (default `[]`): Profiles skipped when profile is a wildcard or "all", e.g. the maintenance accounts. A profile named explicitly is never excluded.
Notes: Pass the items as extra_vars of run_tasks, e.g. {"win_workman_file_copy_items": [{"src": "esercizi/", "profile": "all", "dest": "Esercizi"}]} with t=file_copy-push. The items must be the same for every host of the run. No logoff is needed. Use archive for push of directories with many small files (pull switches by itself above win_workman_file_copy_pull_archive_above); extraction overwrites but never deletes, as win_copy does.

### galene: Galène

- `galene-on`: Default action. On the master (galene-on-master, or win_workman_galene_master true): build galene.exe on the controller if needed, install it as the Galene service with WinSW, open the firewall, write group and tokens, add the teacher shortcut. On any other host: only the shortcut to the master
- `galene-off`: Remove service, firewall rules, directory and both shortcuts (master or client)
- `galene-info`: Master: service, listening sockets, HTTP answer, firewall rules and block rules on galene.exe, version, tokens vs inventory, link speed vs clients. Client: shortcut and reachability of the master. Reports issues, changes nothing
- `galene-build`: Only download the source and WinSW and build galene.exe on the controller
Variables:
- `win_workman_galene_master` bool (default `False`): This host runs the server (teacher PC); same as the master task argument
- `win_workman_galene_master_host` str (default `the teacher sharing a lab group with the host, else the only teacher`): Inventory host the client shortcuts point to
- `win_workman_galene_clients_group` str (default `students`): Inventory group of the clients; the master writes a token for those whose master it is
- `win_workman_galene_group` str (default `lab`): Galène group (room) name
- `win_workman_galene_group_display_name` str (default `Ascolto docente`): Room title shown in the client
- `win_workman_galene_max_clients` int (default `60`): Maximum clients in the room
- `win_workman_galene_master_username` str (default `Docente`): Name the master joins with, shown to the clients
- `win_workman_galene_http_port` int (default `8443`): TCP port of the web server
- `win_workman_galene_udp_port` int (default `8444`): UDP port for all the media
- `win_workman_galene_firewall_remoteip` str (default `LocalSubnet`): Remote addresses allowed by the firewall rules (LocalSubnet, Any or a list)
- `win_workman_galene_firewall_profiles` list (default `['domain', 'private', 'public']`): Firewall profiles of the rules
- `win_workman_galene_install_dir` str (default `C:\Program Files\Galene`): Install directory on the master (removed by off)
- `win_workman_galene_service_name` str (default `Galene`): Windows service name on the master
- `win_workman_galene_secret_file` str (default `{{ win_workman_storage_path }}/galene/<inventory>_secret`): Controller file of the secret the tokens are derived from, created on first use
- `win_workman_galene_token_expires` str (default `2099-12-31T23:59:59Z`): Expiry of the access tokens
- `win_workman_galene_browser` str (default `C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe`): Browser the shortcuts open (Chromium flags --app and --new-window)
- `win_workman_galene_master_shortcut` str (default `Ascolto docente - Trasmetti`): Name of the master's Public Desktop shortcut, without .lnk
- `win_workman_galene_master_shortcut_description` str (default `Trasmetti schermo e audio agli studenti`): Comment of the master's shortcut
- `win_workman_galene_client_shortcut` str (default `Ascolto docente`): Name of the clients' Public Desktop shortcut, without .lnk
- `win_workman_galene_client_shortcut_description` str (default `Guarda e ascolta lo schermo del docente`): Comment of the clients' shortcut
Notes: The master must be the teacher PC: the teacher opens http://localhost, a secure context, so screen and audio sharing work without a certificate. In the browser choose the whole screen and "share system audio". galene.exe is built on the controller, which needs Go (any version from 1.21; the pinned toolchain is downloaded by Go). The tokens on the master list the hosts of the clients group: after adding a client run galene-on-master again. Galène sends one stream per client: about 2.5 Mbit/s each, so a teacher PC on a 100 Mbit/s port is at its limit with 30 students (info warns about it).

### lock: Workstation Lock (maintenance mode)

- `lock-on`: Engage maintenance mode — logon banner, logon restricted to the allowed users, optionally force logoff all users; saves what the host had
- `lock-off`: Disengage maintenance mode and give back what 'on' saved; changes nothing on a host that is not locked
- `lock-reset`: Unlock without the saved state — empty legal notice, last username shown, logon right set to the fallback users, saved state dropped. For a host left locked with its saved state lost; whatever it had before the lock is not restored
Variables:
- `win_workman_mode_title` str (default `Maintenance in progress`): Title shown on the lock screen
- `win_workman_mode_text` str (default `The system is currently undergoing maintenance. Contact IT for assistance.`): Body text shown on the lock screen
- `win_workman_mode_force_logoff` bool (default `True`): Force logoff of all interactive sessions when engaging lock
- `win_workman_mode_interactive_logon_users` list (default `['Administrators']`): Groups/users still allowed to log on while lock is active
- `win_workman_mode_interactive_logon_fallback_users` list (default `['S-1-5-32-544', 'S-1-5-32-545', 'S-1-5-32-551']`): Who may log on when there is nothing to restore (off with an empty saved right, and reset). Default Administrators, Users, Backup Operators as SIDs
Notes: Does not install software. A run that stops between on and off leaves the host locked: put lock-off in the always section of a block, or run it later. Remote Desktop logons are not restricted.

### logoff: User Logoff

- `logoff-on`: Force logoff of every user session, Active or Disconnected, and wait for them to end
Variables:
- `win_workman_logoff_timeout_seconds` int (default `300`): Seconds to wait for the sessions to end; the task fails if any is left
Notes: Does not install software.

### ms_account: Microsoft Account (block/unblock)

- `ms_account-on`: Default. Block Microsoft accounts (NoConnectedUser=3, MicrosoftAccount DisableUserAuth=1): local accounts only
- `ms_account-off`: Allow Microsoft accounts again (removes both policy values)
Notes: Does not install software; manages a registry/policy setting only.

### oobe: Windows OOBE

- `oobe-on`: Enable Windows Out-Of-Box Experience (OOBE) flow
- `oobe-off`: Suppress/skip OOBE on next logon
Notes: Does not install software; manages registry keys that control the OOBE flow.

### openssh: OpenSSH Server

- `openssh-info`: Default. Report how OpenSSH Server is installed (msi, capability), its version and the state of the sshd service; changes nothing
- `openssh-update`: Upgrade an MSI installation of OpenSSH Server to the release in vars/main/msi.yaml. Checks the current sshd_config with the new sshd first, runs msiexec from a SYSTEM scheduled task outside the SSH session, reconnects and reads the outcome. Refuses a capability installation (updated by Windows Update)
- `openssh-harden`: Apply the hardened OpenSSH configuration (authorized keys, pubkey auth on, password and keyboard-interactive auth off, AllowUsers), test it with sshd -t and restart sshd if it changed
- `openssh-unharden`: Revert the OpenSSH configuration to the defaults
- `openssh-on`: Alias for harden; it installs nothing
- `openssh-off`: Alias for unharden; it never uninstalls OpenSSH
Variables:
- `win_workman_openssh_update_up_timeout` int (default `600`): update: seconds to wait for sshd and for the outcome of the upgrade once it has started
- `win_workman_openssh_rollback_seconds` int (default `120`): harden/unharden over SSH: seconds after the sshd restart at which the host puts the previous sshd_config back, unless Ansible has connected again with the new one
- `win_workman_openssh_manage_authorized_keys` bool (default `True`): Deploy authorized_keys from ansible_ssh_pub_key_path
- `win_workman_openssh_enable_pubkey_auth` bool (default `True`): Enable public key authentication
- `win_workman_openssh_disable_password_auth` bool (default `True`): Disable password-based SSH authentication
- `win_workman_openssh_manage_allow_users` bool (default `True`): Restrict SSH access to ansible_user (AllowUsers, written in lower case, a domain account as user?domain*)
Notes: Requires OpenSSH Server to be already installed. Roll out update on one host first, then the lab: a host whose sshd does not come back needs console access. Replaces the secure_ssh role, which is kept as a deprecated alias: secure_ssh and secure_ssh-on run openssh-harden, secure_ssh-off runs openssh-unharden, and the win_workman_secure_ssh_* variables are still honoured as fallbacks.

### optimize: Disk Optimization

- `optimize-on`: Run disk optimization (TRIM for SSDs, defrag for HDDs) on target volumes
Variables:
- `win_workman_optimize_volumes` list (default `['C']`): Drive letters to optimize
- `win_workman_optimize_defrag` bool (default `False`): Force defragmentation even on SSDs (not recommended)
- `win_workman_optimize_when_busy` str (default `skip`): A volume Windows is already optimizing (ScheduledDefrag running, a defrag.exe on it): skip (neither failed nor changed, the reason in the result), wait (up to win_workman_optimize_wait_timeout, then try; skipped if still busy) or fail
- `win_workman_optimize_wait_timeout` int (default `1800`): Seconds optimize waits for Windows' own optimization with win_workman_optimize_when_busy wait (seen lasting 20-27 minutes)
Notes: Only 'on' is implemented; there is no 'off'. Without win_workman_optimize_defrag Windows picks the operation by media type: retrim on SSDs, analysis and defragmentation on HDDs, which can take long.

### ping: Host Ping

- `ping-on`: Ping the target host and report reachability
Notes: Does not install software. Useful as a connectivity check before other tasks.

### ps_policy: PowerShell Execution Policy

- `ps_policy-set`: Apply an execution policy (default action). The policy can be passed as task argument, e.g. ps_policy-set-AllSigned
- `ps_policy-reset`: Remove the value this role writes, so Windows falls back to its default (Restricted on client editions)
- `ps_policy-on`: Alias for 'set' — applies win_workman_ps_policy
- `ps_policy-off`: Alias for 'reset'
- `ps_policy-info`: Report the machine-wide scopes and the resulting policy without changing them
Variables:
- `win_workman_ps_policy` str (default `RemoteSigned`): Policy applied when no argument is given: Restricted, AllSigned, RemoteSigned, Unrestricted or Bypass
- `win_workman_ps_policy_mode` str (default `local_machine`): local_machine writes the LocalMachine scope (64 and 32 bit), which users may override for themselves; machine_policy writes the "Turn on Script Execution" policy key, which wins over every scope but is overwritten by a domain GPO that sets it
Notes: Windows PowerShell 5.1 only; PowerShell 7 defaults to RemoteSigned on its own. Needed by tools that ship .ps1 shims (npm, npx) or activation scripts (venv Activate.ps1): on Windows client the default Restricted blocks them. The nodejs roles call ps_policy-on as a dependency. In local_machine mode, a GPO that sets the policy wins: set warns about it.

### restart: System Restart

- `restart-on`: Restart the host immediately
- `restart-if`: Restart only if the condition holds; the condition is required, and the only one supported is pending: restart-if-pending restarts when a reboot is pending (CBS, WUA, PendingFileRenameOperations, WinSxS). A bare restart-if fails validation
- `restart-settle`: For a host just switched on (Wake-on-LAN): wait until it is ready (sshd up, component servicing idle: TiWorker without CPU, CBS.log quiet; up 180 s while a CBS, WU or pending.xml reboot flag is set), riding out the reboots Windows makes on its own to complete updates, then restart it while one of those flags is set, at most 3 times (PendingFileRenameOperations alone is only reported). Run it before maintenance tasks, so that they do not run into a reboot of Windows
Variables:
- `win_workman_restart_timeout` int (default `600`): Seconds to wait for the host after the reboot, until it is ready (sshd up, servicing idle).
- `win_workman_restart_servicing_wait` int (default `1800`): Seconds to wait, before rebooting, for an automatic repair, DISM or sfc to end: a shutdown would wait on them. Still busy then, the host fails and does not reboot.
- `win_workman_restart_when_busy` str (default `fail`): force: reboot without waiting for that servicing.
- `win_workman_restart_shutdown_timeout` int (default `1800`): Seconds the host may take to go down once the reboot is sent (updates installed at shutdown take minutes).
- `win_workman_restart_stuck_minutes` int (default `5`): Minutes TiWorker may use no CPU while TrustedInstaller holds the shutdown (PRESHUTDOWN) before the host fails as held by stuck servicing.
- `win_workman_restart_settle_timeout` int (default `1800`): settle: seconds the host has to be ready; not ready then, it fails with what servicing was doing.
- `win_workman_restart_settle_uptime` int (default `180`): settle: seconds the host must have been up to count as ready while a reboot flag (CBS, WU, pending.xml) is set, also after its own restarts; without one, no minimum.
- `win_workman_restart_settle_pending` str (default `restart`): settle, with a reboot pending: restart, or fail the host without restarting it.
- `win_workman_restart_settle_rounds` int (default `3`): settle: most restarts; a reboot still pending then fails the host.
Notes: Does not install software. Use 'restart-if-pending' after updates or installs that require a reboot.

### scoobe: SCOOBE (finish setting up your device)

- `scoobe-info`: Report the SCOOBE settings of every user profile and the Default profile (default action)
- `scoobe-off`: Suppress the "Let's finish setting up your device" page shown at logon after updates, in every profile and in the Default profile
- `scoobe-on`: Remove the values written by 'off', giving Windows back its default behaviour
Variables:
- `win_workman_scoobe_profiles_include_default` bool (default `True`): Also write the Default profile, template for accounts created later
Notes: Per-user settings (UserProfileEngagement\ScoobeSystemSettingEnabled, ContentDeliveryManager\SubscribedContent-310093Enabled, the CloudContent user policy DisableWindowsSpotlightWindowsWelcomeExperience), written into every profile hive: loaded hives in place, the others loaded from NTUSER.DAT. No logoff or reboot; takes effect at the next logon. A profile whose hive is held by another process is reported as unavailable. Not the first-boot OOBE: that is the oobe role.

### secure_ssh: Secure SSH (deprecated, use openssh)

- `secure_ssh-on`: Deprecated: runs openssh-harden
- `secure_ssh-off`: Deprecated: runs openssh-unharden
Notes: Deprecated alias of the openssh role, to be removed in a later release. The win_workman_secure_ssh_* variables still work as fallbacks of the win_workman_openssh_* ones.

### sfc: System File Checker (sfc)

- `sfc-on`: Run sfc /scannow to scan and repair protected system files
Variables:
- `win_workman_restart` bool (default `True`): Restart the host, whoever is logged on: before the scan when Windows has a reboot pending, after it when the repair completes at the next boot. false skips both
- `win_workman_sfc_timeout` int (default `3600`): Seconds sfc may take before the host fails, the message saying what component servicing was doing (an automatic repair of Windows, DISM, a servicing session). sfc is not stopped. 0: no limit.
Notes: Reports how many files were repaired and their paths. Does not install software. Consider running 'wim-repair' first for severe corruption. Fails when sfc cannot repair a file and when it did not scan at all, e.g. with a repair pending that needs a restart.

### shutdown: System Shutdown

- `shutdown-on`: Shut down the host (delay: win_workman_shutdown_timeout seconds, default 30) and wait until it goes offline, failing if it does not; set win_workman_shutdown_wait=false to return as soon as the command is sent
- `shutdown-no_wait`: Shut down the host as 'on' but return as soon as the command is sent, even with win_workman_shutdown_wait=true
- `shutdown-abort`: Abort a pending shutdown previously scheduled with 'on'
- `shutdown-a`: Alias for 'abort'
- `shutdown-wait`: Shut down the host and wait until it goes offline, even with win_workman_shutdown_wait=false
- `shutdown-if`: Shut down only if the condition holds; the condition is required, and the only one supported is nouser: shutdown-if-nouser shuts down when no user session is open in any state (a locked or disconnected session keeps the host on) and otherwise reports who is logged on. Waits for the shutdown as 'on' does. A bare shutdown-if fails validation
Variables:
- `win_workman_shutdown_timeout` int (default `30`): Seconds of notice before the shutdown; the logged-on user can cancel it with shutdown /a
- `win_workman_shutdown_wait` bool (default `True`): After on and if-nouser, wait from the controller for the host to go offline and fail if it does not
- `win_workman_shutdown_wait_timeout` int (default `900`): Seconds the wait allows on top of the delay (hosts installing updates at shutdown)
Notes: Does not install software. A host whose connection port does not answer within 5 s counts as already off for every action: skipped with the message "already off", no error, so a group partly off shuts down cleanly (a host on with sshd stopped or the port filtered looks the same). Override the delay with -e win_workman_shutdown_timeout=<seconds>. The wait watches the connection port from the controller; win_workman_shutdown_wait_timeout (default 900) is the margin after the delay, sized for hosts installing updates at shutdown.

### sysinfo: System Information

- `sysinfo-on`: Collect system information and print a per-host line plus an aggregated summary (default action). Optional args select sections, e.g. 'sysinfo-on-os-disk'
- `sysinfo-os`: Collect only the OS section (Windows edition, DisplayVersion, build, uptime)
- `sysinfo-security`: Collect only the security section: TPM state and provisioning, Secure Boot, firmware type and partition style. Not collected by default because it costs about a second per host
- `sysinfo-wu`: Collect only the Windows Update section: update policy, pause state, appraiser upgrade indicators and the setup compatibility report
- `sysinfo-full`: Collect and dump the whole information dictionary for each host
- `sysinfo-save`: Collect and write an aggregated JSON report to win_workman_sysinfo_dest on the controller
Variables:
- `win_workman_sysinfo_sections` list (default `['os', 'identity', 'hw', 'disk', 'net', 'wu']`): Sections collected when the task string carries no explicit section list. Available sections: os, identity, hw, disk, net, security, wu. "security" is opt-in: Get-Tpm and Get-Disk cost about a second per host, so ask for it explicitly, e.g. 'sysinfo-on-os-security'
- `win_workman_sysinfo_dest` str (default `/tmp/win_workman_sysinfo.json`): Controller-side path for the JSON report written by the 'save' action. Must be absolute: a relative path resolves against the collection playbook directory, not the project directory
Notes: Read-only: never changes state on the target. Collects everything in a single PowerShell round-trip and does not rely on gathered facts. Results are exposed as the win_workman_sysinfo fact, so other roles can branch on OS build or hardware. Sections can be narrowed per task, e.g. 'sysinfo-on-os' for a fast Windows version check across a lab, or 'sysinfo-on-os-security-wu' to see why a feature update is not being offered. The security section needs an elevated session for Get-Tpm and Confirm-SecureBootUEFI; without it the section degrades to an error entry instead of failing the run. Beware that the appraiser indicators and the compatibility report are stored values, not recomputed on read: after a BIOS change they keep reporting the old reason until the Microsoft Compatibility Appraiser task runs again.

### uup_wim: Windows image from UUP dump

- `uup_wim-build`: On one Windows host, download the UUP set of a build from Microsoft by the list of UUP dump, make install.wim with the updates integrated, and bring it to win_workman_uup_wim_root on the controller (default action)
- `uup_wim-search`: List the builds at UUP dump that start with win_workman_uup_wim_build, and the build of the host. Changes nothing.
- `uup_wim-clean`: Stop a build running and remove the working folder of the host
- `uup_wim-on`: Alias for build
- `uup_wim-off`: Alias for clean
Variables:
- `win_workman_uup_wim_build` str: The build, like 26200.10075. Required by build; search takes 26200 too.
- `win_workman_uup_wim_lang` str (default `it-it`): Language
- `win_workman_uup_wim_edition` str (default `professional`): Edition, as UUP dump names it
- `win_workman_uup_wim_uuid` str: The update at UUP dump, when several have the same build
- `win_workman_uup_wim_root` str (default `{{ win_workman_storage_path }}/uup_wim`): Controller folder of the images
- `win_workman_uup_wim_fetch` bool (default `True`): Bring the image to the controller. false leaves it on the host.
- `win_workman_uup_wim_dir` str (default `C:\uup_wim`): Working folder on the host, without spaces, made and removed by the role
- `win_workman_uup_wim_min_free_gib` int (default `60`): Free space needed on the drive of the working folder
- `win_workman_uup_wim_keep` bool (default `False`): Keep downloads and image on the host after the build
- `win_workman_uup_wim_timeout` int (default `21600`): Seconds allowed to the whole build
Notes: For wim-repair (DISM) when Windows Update and the Microsoft ISO do not do: the image is of the very build asked, so take the build of the PC to repair (sysinfo, or search). UUP dump is a community site, not Microsoft's: the files come from Microsoft's servers with the sha256 of its list, and its converter (pinned by digest) runs as SYSTEM. Use a Windows 10 or 11 host set apart for it, never a PC in use; about 60 GB free, two to three hours, with no restart pending. Long: start it with background=true. A build whose run lost the connection is followed by a new run of the same build.

### visual_effects: Visual Effects

- `visual_effects-set`: Apply a preset to every profile (default action). The preset can be passed as task argument, e.g. visual_effects-set-balanced. Presets: minimal (every effect off except font smoothing), balanced (animations, fades, shadows and Peek off; font smoothing, thumbnails, window contents while dragging, translucent selection and icon label shadows kept), full (best appearance), default (a fresh Windows 11 profile)
- `visual_effects-reset`: Restore the visual effects of a fresh Windows 11 profile (same as set-default)
- `visual_effects-on`: Alias for 'set' — applies win_workman_visual_effects_preset
- `visual_effects-off`: Alias for 'reset'
- `visual_effects-info`: Report the preset of every user profile (minimal, balanced, full, default, custom when changed by hand, unset when never customised) without changing it
Variables:
- `win_workman_visual_effects_preset` str (default `minimal`): Preset applied when no argument is given: minimal, balanced, full, default
- `win_workman_visual_effects_profiles_include_default` bool (default `True`): Apply to the default user profile (new user template)
Notes: Per-user setting written into each profile hive, so it applies at the next logon. Profiles of users currently logged in are skipped: set and reset force a logoff first. No reboot required. minimal is worth it on old hardware with integrated graphics and little RAM. win_workman_profiles_include / win_workman_profiles_exclude (name or DOMAIN\name globs) narrow the profiles set and reset write.

### w32time: Windows Time

- `w32time-info`: Read only (default action): mode, source, offset measured against it, last sync, clock jumps since boot and a verdict (ok, offset, stale, cmos, unreachable, dc_not_found, secure_channel, dc_no_ntp, policy); on a domain member also the DC, the secure channel and the DNS servers
- `w32time-on`: Configure the time source for the host (ntp servers in client mode on a workgroup host, the domain hierarchy on a domain member), set the service to automatic (delayed start), then resync. A mode can be passed as argument, e.g. w32time-on-ntp. In auto, a member that cannot use its DC (not found, secure channel refused) fails and keeps its time source
- `w32time-resync`: Resync now and wait until the offset is within win_workman_w32time_max_offset; corrects any offset by stepping the clock, moving the phase limits of W32Time for the resync only
- `w32time-off`: Back to the Windows defaults for the host (time.windows.com on a workgroup host, the domain hierarchy on a member)
Variables:
- `win_workman_w32time_mode` str (default `auto`): auto (domain members follow the domain, other hosts the NTP servers), ntp or domain
- `win_workman_w32time_servers` list (default `['time.windows.com']`): NTP servers of the ntp mode; a comma-separated string also works
- `win_workman_w32time_poll_interval` int (default `3600`): Longest interval between polls in the ntp mode, seconds (64-65536), rounded down to a power of two
- `win_workman_w32time_override_domain` bool (default `False`): Allow the ntp mode on a domain member
- `win_workman_w32time_domain_fallback` str (default `none`): auto on a member that cannot use its DC and has no working time source: none leaves it as it is, ntp sets the NTP servers. It fails either way
- `win_workman_w32time_max_offset` int (default `2`): Seconds of offset above which info reports the host out of sync and resync fails
- `win_workman_w32time_resync_timeout` int (default `60`): Seconds resync waits for the clock to come within the offset
Notes: Domain members keep the domain hierarchy unless ntp is asked with win_workman_w32time_override_domain: a DC that gives no time is a DC problem (chrony or ntpd with ntp_signd on a Samba DC), reported by info as dc_no_ntp. A DC the host cannot find (dc_not_found: its DNS servers are not the domain's) or that refuses its computer account (secure_channel) is a host problem: auto then leaves the time source as it is. With web_lock on, a server outside the lab network is blocked: allow it or use one inside. Group Policy on W32Time wins: on and off then write nothing.

### wallpaper: Wallpaper Management

- `wallpaper-on`: Copy the wallpaper, apply it to every local profile and lock it on that file (set + lock). Forces a logoff of the interactive sessions first.
- `wallpaper-off`: Restore the Windows default wallpaper in every profile and remove the lock (reset + unlock). The deployed file is left in place. Forces a logoff first.
- `wallpaper-set`: Copy the wallpaper to the host and write it into every local profile, including the Default profile, without locking it. Clears the per-profile wallpaper cache. A profile that is already locked is locked again on the new file. Forces a logoff first.
- `wallpaper-reset`: Restore the Windows default wallpaper in every profile and clear the per-profile wallpaper cache. A profile that is already locked is locked again on the default wallpaper. Forces a logoff first.
- `wallpaper-lock`: Prevent users from changing the wallpaper, whatever it is now: each profile is locked on its current picture through the Desktop Wallpaper policy, and the Background settings are hidden. A picture inside the user's profile is copied to win_workman_wallpaper_lock_dir first; solid colour, slideshow, Spotlight or a missing file fall back to win_workman_wallpaper_default_path. A profile already locked keeps its locked picture. Needs no prior set. Forces a logoff first.
- `wallpaper-unlock`: Remove the wallpaper lock from every profile. Forces a logoff first.
- `wallpaper-history`: Requires the 'rm' argument (wallpaper-history-rm). Clears the recent wallpaper list of the Background settings in every profile. Forces a logoff first.
Variables:
- `win_workman_wallpaper_source` str (default `{{ role_path }}/files/default_wallpaper.png`): Image file on the controller to deploy as wallpaper (a file, not a directory)
- `win_workman_wallpaper_dir` str (default `C:\ProgramData\Wallpaper`): Destination directory on the remote host
- `win_workman_wallpaper_path` str (default `{{ win_workman_wallpaper_dir }}\wallpaper.png`): Full destination path on the remote host, written to the registry
- `win_workman_wallpaper_lock_dir` str (default `{{ win_workman_wallpaper_dir }}\locked`): Where lock copies a picture that lives inside a user profile, out of the user's reach
- `win_workman_wallpaper_set_style` str (default `10`): Wallpaper style: 0=center, 2=stretch, 6=fit, 10=fill, 22=span
- `win_workman_wallpaper_set_tile` str (default `0`): Tiling: 0=off, 1=on
- `win_workman_wallpaper_profiles_include_default` bool (default `True`): Apply wallpaper to the default user profile (new user template)
- `win_workman_wallpaper_default_path` str (default `{{ ansible_env.SystemRoot | default('C:\Windows') }}\Web\Wallpaper\Windows\img0.jpg`): Wallpaper restored by reset
- `win_workman_wallpaper_default_style` str (default `10`): Style restored by reset
- `win_workman_wallpaper_default_tile` str (default `0`): Tiling restored by reset
Notes: Per-user settings written into each profile hive, Default profile included: every action forces a logoff first and skips profiles still logged on. win_workman_profiles_include / win_workman_profiles_exclude (name or DOMAIN\name globs) narrow the profiles written.

### web_lock: Web lock (outbound firewall block)

- `web_lock-on`: Block every outbound connection outside the lab network and the allowed addresses: one Block rule in Windows Firewall, firewall enabled on every profile, SSH (from anywhere) and win_workman_web_lock_inbound allowed in; saves the profiles' setting. Run again to update the addresses
- `web_lock-off`: Remove the role's rules and give back the profiles' setting saved by 'on'; on a host not locked changes nothing
- `web_lock-status`: Report whether the lock is in force (rule active, profiles enabled) and the blocked ranges
Variables:
- `win_workman_web_lock_allow` list (default `[]`): Addresses still reachable besides the lab network (address, a.b.c.d/n or a-b, IPv4/IPv6, no names), e.g. a DC or DNS server on another network
- `win_workman_web_lock_deny` list (default `[]`): Addresses blocked even inside the allowed ones, e.g. an HTTP proxy in the lab network
- `win_workman_web_lock_auto_subnet` bool (default `True`): Allow the network (address/prefix) of the interface Ansible reaches the host on
- `win_workman_web_lock_wifi_pin` bool (default `True`): On Wi-Fi, keep the host on its network while locked (netsh wlan filters), or Windows moves to another known network
- `win_workman_web_lock_inbound` list (default `[{'name': 'veyon', 'port': 11100}]`): Inbound ports kept open while locked besides SSH: {name, port, protocol TCP|UDP, from lab|any|addresses}, e.g. {name: rdp, port: 3389}
Notes: Blocks all traffic out, not only the web: a DC, DNS, file or licence server on another network must be in win_workman_web_lock_allow. Holds against portable programs such as Tor Browser only if the students are not administrators. Apply to student PCs, never to the teacher's. Veyon's demo mode connects out to the teacher's PC: it must be in the lab network or allowed.

### widgets: Windows Widgets

- `widgets-on`: Log off every user session, then allow the Windows 11 Widgets panel (AllowNewsAndInterests=1)
- `widgets-off`: Log off every user session, then disable the Windows 11 Widgets panel (AllowNewsAndInterests=0)
Notes: Does not install software; manages policy/registry only. Both actions log users off on every run, even when the policy already has the value.

### wim: Windows Image (DISM)

- `wim-scan`: Scan the component store for corruption (DISM /ScanHealth) and report how much was detected, the versions of the damaged components (Versions, OlderThanBuild) and the image that may repair them (SuggestedSource, a hint)
- `wim-check`: Default. Check whether the component store is repairable (DISM /CheckHealth), from the flag left by the last scan or repair
- `wim-repair`: Repair the component store (DISM /RestoreHealth), from Windows Update or from a local source
- `wim-history`: Read only: what Windows servicing did to the component store since a date, one line per event from CBS.log, its rotated and archived logs (.cab) and the System and Setup logs: maintenance passes, deep cleanups with the packages they pruned by build, scavenges, update installs, store checks and repairs, reboots with who asked
Variables:
- `win_workman_wim_check_fail_on_repairable` bool (default `True`): 'check' fails on a Repairable store. false reports the state without failing, so the tasks after it still run; NonRecoverable and errors fail anyway.
- `win_workman_wim_scan_fail_on_repairable` bool (default `True`): 'scan' fails on a Repairable store. false reports state and counts without failing, so the tasks after it still run; NonRecoverable and errors fail anyway.
- `win_workman_wim_timeout` int (default `2700`): Seconds 'scan' and 'check' may take before the host fails, the message saying what component servicing was doing (an automatic repair of Windows, another DISM, a servicing session). 0: no limit.
- `win_workman_wim_repair_servicing_wait` int (default `1800`): Seconds 'repair' waits for Windows to finish servicing the store on its own (automatic repair, update install, DISM, sfc) before it starts; still busy then, the host fails with the reasons. 0: no wait.
- `win_workman_wim_repair_timeout` int (default `5400`): Seconds 'repair' may take before the host fails, the message saying what component servicing was doing. DISM is not stopped. 0: no limit.
- `win_workman_wim_history_since` str: 'history' from this date, host time: yyyy-MM-dd or 'yyyy-MM-dd HH:mm'. Empty: 7 days back.
- `win_workman_wim_history_lines` int (default `200`): 'history' shows at most this many lines, the newest; the deep cleanups and their packages are always given.
- `win_workman_restart` bool (default `True`): 'repair' restarts the host first, whoever is logged on, when Windows has a reboot pending: RestoreHealth cannot run with one. false skips it
- `win_workman_wim_repair_source` str: Local source for 'repair': wim:C:\Temp\install.wim:1 (or esd:) with its index, iso:C:\Temp\Win11.iso (mounted for the repair; edition from win_workman_wim_repair_edition) or a folder of components (a Windows directory or its WinSxS). Empty: Windows Update.
- `win_workman_wim_repair_edition` str: With an iso: source, the edition whose image is used: its index, its name (Windows 11 Pro) or its edition ID (Professional). Empty: the host's own.
- `win_workman_wim_repair_limit_access` bool (default `True`): With a source, keep DISM from falling back on Windows Update (/LimitAccess). Ignored without a source.
Notes: Does not install software. Typical sequence: check → scan → repair; history to see what Windows did to the store before (was it our run?). The source path is local to the host: no UNC paths. DISM repairs a component only from a copy in the very same version, which may be older than the build: damaged 24H2 base components (26100.1455-1742, removed by the deep cleanup of Windows) need the 26100.1742 image, not StartComponentCleanup nor Windows Update; recent and base together: the host build image, then 26100.1742.

### win_iso: Windows installation ISO

- `win_iso-build`: Build an unattended installation ISO from a Microsoft ISO in win_workman_win_iso_root (default action): only the chosen editions, the local administrator of the target host, OpenSSH Server ready from the first boot. An argument picks how OpenSSH gets there: win_iso-build-msi (default), win_iso-build-dism, win_iso-build-none.
- `win_iso-info`: Without a source, list the ISOs in win_workman_win_iso_root; with one, list its editions and those build would keep. Changes nothing.
- `win_iso-on`: Alias for build
Variables:
- `win_workman_win_iso_source` str: The Microsoft ISO, relative to win_workman_win_iso_root or absolute. Required by build.
- `win_workman_win_iso_root` str (default `{{ win_workman_storage_path }}/win_iso`): Controller folder of the ISOs, source and output
- `win_workman_win_iso_output` str: Output ISO, relative to the root or absolute. Empty means <source>-unattended.iso.
- `win_workman_win_iso_work_dir` str: Absolute controller folder for the private build directory (about twice the ISO, password in clear, removed at the end). Empty means the folder of the output.
- `win_workman_win_iso_ssh` str (default `msi`): msi: the Win32-OpenSSH MSI installed during Setup, not updated by Windows Update. dism: the Windows capability added to the image by DISM on the target host, updated by Windows Update. none: no SSH. A task argument wins.
- `win_workman_win_iso_fod_source` str: ssh=dism: the Languages and Optional Features ISO of the servicing branch of the image (26100 for 24H2/25H2/26H2), relative to the root or absolute.
- `win_workman_win_iso_editions` list (default `['Core', 'Professional', 'Education', 'ProfessionalEducation']`): Editions kept, by edition ID, name or index of the source. Empty keeps all.
- `win_workman_win_iso_image` str: Edition installed without asking (index in the output, name or edition ID). Empty: Setup asks, or uses the edition of the key in the firmware.
- `win_workman_win_iso_wipe_disk` bool (default `False`): Erase disk 0 without asking. A PC booting from a forgotten stick then reinstalls itself.
- `win_workman_win_iso_product_key` str: Product key for PCs without one in the firmware
- `win_workman_win_iso_dism_dir` str (default `C:\win_iso`): ssh=dism, working folder on the target host, removed at the end
- `win_workman_win_iso_dism_min_free_gib` int (default `30`): ssh=dism, free GiB the target host needs beyond the size of install.wim (checked before copying)
- `win_workman_win_iso_dism_timeout` int (default `3600`): ssh=dism, seconds allowed to each edition (mount, add, commit)
- `win_workman_win_iso_bypass_requirements` bool (default `True`): Lift the TPM, Secure Boot and RAM checks of Setup
- `win_workman_win_iso_prevent_bitlocker` bool (default `True`): No automatic device encryption
- `win_workman_win_iso_computer_name` str (default `*`): Computer name given by Setup; '*' is random
- `win_workman_win_iso_setup_language` str: Language of Setup and of the installed UI. Empty means the one of the ISO.
- `win_workman_win_iso_locale` str (default `it-IT`): System and user locale
- `win_workman_win_iso_input_locale` str (default `0410:00000410`): Keyboard layout
- `win_workman_win_iso_timezone` str (default `W. Europe Standard Time`): Time zone, Windows name
- `win_workman_win_iso_organization` str (default `win_workman`): Registered organisation
- `win_workman_win_iso_user` str (default `{{ ansible_user }}`): Local administrator created by Setup (empty if ansible_user is undefined); build fails if empty
- `win_workman_win_iso_password` str (default `{{ ansible_password }}`): Its password, written in clear into the ISO (empty if ansible_password is undefined); build fails if empty
- `win_workman_win_iso_authorized_key_file` str (default `{{ ansible_ssh_pub_key_path }}`): Controller public key added to administrators_authorized_keys when the file exists
Notes: Runs on the controller; target exactly one host, which gives the credentials written into the ISO (ansible_user, ansible_password, so the ISO is per lab). With msi or none nothing connects to the host, which may be off. With dism the host must be a reachable Windows PC with about 40 GB free: install.wim goes there and back over SSH and DISM mounts each edition (several minutes each). Long: start it with background=true. Needs 7z, genisoimage, wimlib-imagex and blkid on the controller. The ISO holds the password in clear and is written mode 0600.

### wol: Wake-on-LAN

- `wol-on`: Send a Wake-on-LAN magic packet to the target host's MAC address
Variables:
- `win_workman_wol_packets` int (default `3`): Magic packets sent, one second apart
- `win_workman_wol_timeout` int (default `300`): Seconds to wait for the host to answer on ansible_port (default 22)
Notes: Runs on the controller, without connecting to the host. Requires ansible_mac in the inventory (fails without it); sends to ansible_broadcast when set, else the default broadcast. Then waits for ansible_host (else the inventory name) on ansible_port (22 when unset).

### wu: Windows Update

- `wu-run`: Install Windows updates. wu-run / wu-run-security: security, critical, rollups, Defender definitions. wu-run-full: all but feature updates. wu-run-upgrades: feature updates only. wu-run-cat-<a>+<b>: explicit categories (security, critical, rollups, definitions, updates, drivers, featurepacks, servicepacks, tools, upgrades, ...). wu-run-optional-<a>+<b>: the same categories among the updates offered as optional (preview cumulatives, optional feature updates and drivers), installed as SYSTEM through the Windows Update Agent. Then reports build before/after and each update's outcome (fact win_workman_wu_report); fails if an update fails to install or the search fails (0x80240438: Windows Update unreachable)
- `wu-scan`: Read-only: list what Windows Update offers, both the updates wu-run can install and the optional ones (fact win_workman_wu_scan with build, pending, optional). Fails when the search fails (0x80240438: Windows Update unreachable) instead of reporting nothing offered
- `wu-sync_ui`: Bring the Windows Update page of Settings in line with what is installed: an interactive Update Orchestrator scan in the logged-on user's session, then a wait for the new scan date. Fixes updates already installed by wu-run that Settings still offers ("Scarica e installa") or shows as failed. Skips hosts with nobody logged on. wu-run does it on its own after installing (win_workman_wu_sync_ui)
- `wu-reset`: By hand only, for a host whose Windows Update state is stuck (reboot asked for at every logon, history entries left in progress with 0x80242014, a "versione di ripristino" of an older release): stops the update services, renames SoftwareDistribution, catroot2 and the Update Orchestrator store (kept as .wu-reset-<stamp>, earlier copies deleted), clears RebootRequired, starts the services, then refreshes Settings and lists what is offered. Loses the download cache and the history in Settings. Refuses while updates are installing (TiWorker running)
- `wu-on`: Resume Windows Update (alias for resume)
- `wu-off`: Pause Windows Update for win_workman_wu_default_max_pause_days days (35), still bounded by FlightSettingsMaxPauseDays
- `wu-pause`: Pause Windows Update. Bare wu-pause uses win_workman_wu_pause_months plus win_workman_wu_pause_days; wu-pause-<n>[-d|-w|-m] gives the duration in days, weeks or calendar months (end date computed on the host, e.g. wu-pause-1-m on 10 Nov ends on 10 Dec). A pause longer than FlightSettingsMaxPauseDays (default 35) is shortened to it; raise it with max_pause_days first
- `wu-max_pause_days`: Read or set FlightSettingsMaxPauseDays: without args reports current value; with a duration (e.g. max_pause_days-35, max_pause_days-5-w, max_pause_days-6-m) sets the cap, in days (a month counts as 31). The cap only bounds wu-pause/wu-off of this role: on 25H2 and 26H2 the "Seleziona data" picker of Settings ignores it and stays at 35 days. The picker follows the SetMaxPauseDays policy instead, which accepts 1-35 and can only lower it. To pause beyond 35 days, raise the cap here, then wu-pause-<n>: Settings accepts and shows the longer pause
- `wu-resume`: Resume Windows Update (clear pause)
- `wu-is_paused`: Check if Windows Update is currently paused (sets win_workman_wu_is_paused fact)
- `wu-policy_standard`: Restore the default Windows Update policy: WaaSMedicSvc manual with default recovery, automatic updates on, no WSUS; removes AUOptions, NoAutoRebootWithLoggedOnUsers and ExcludeWUDriversInQualityUpdate
- `wu-policy_ansible_managed`: Removed; fails on purpose. Use pause/off, or policy_standard to restore the default policy
Variables:
- `win_workman_wu_pause_days` int (default `7`): Days of a bare 'pause', added to win_workman_wu_pause_months
- `win_workman_wu_pause_months` int (default `0`): Calendar months of a bare 'pause'
- `win_workman_wu_default_max_pause_days` int (default `35`): Maximum pause duration used by 'off' and as reset target for max_pause_days-0
- `win_workman_wu_default_profile` str (default `security`): Profile used by a bare wu-run
- `win_workman_wu_profiles` dict (default `{'security': {'categories': ['security', 'critical', 'rollups', 'definitions'], 'skip_optional': True}, 'full': {'categories': ['security', 'critical', 'rollups', 'definitions', 'updates', 'drivers', 'featurepacks', 'servicepacks', 'tools'], 'skip_optional': False}, 'upgrades': {'categories': ['upgrades'], 'skip_optional': False}}`): Profiles of wu-run-<name>: categories (aliases) and skip_optional (drop BrowseOnly updates; not the OptionalInstallation ones, which only wu-run-optional-... reaches). A profile added here is run as wu-run-<name>
- `win_workman_wu_categories` list (default `[]`): Category aliases replacing the chosen profile's categories (a wu-run-cat-... selector still wins)
- `win_workman_restart` bool (default `True`): Allow restart after update installation if required
- `win_workman_wu_reboot_timeout` int (default `1800`): Seconds wu-run waits after each restart for the host to be back with servicing idle (a cumulative can take several Windows-driven reboots)
- `win_workman_wu_max_rounds` int (default `5`): Install rounds in one wu-run, each followed by a restart when needed
- `win_workman_wu_retries` int (default `3`): Failed rounds wu-run tries again, on top of the rounds, when Windows was installing updates itself (0x80240016, 0x80240035, 0x8007139F, a reboot pending) or a download timed out (0x8024401C...). 0: a failed round fails the host
- `win_workman_wu_busy_timeout` int (default `1800`): Seconds wu-run waits for Windows to finish its own servicing, at the start and before a retry
- `win_workman_wu_retry_delays` list (default `[60, 180, 300]`): Seconds before each retry of a failed download, in order
- `win_workman_wu_stall_timeout` int (default `900`): Seconds a download may go without moving a byte before wu-run stops it; the round then counts as a failed download (0x80072EE2) and is tried again. The Windows Update Agent itself never times a stalled download out. 0: no watch
- `win_workman_wu_optional_timeout` int (default `7200`): Seconds wu-run-optional-... may take to download and install in one round
- `win_workman_wu_sync_ui` bool (default `True`): After a wu-run that installed something, refresh the Windows Update page of Settings (as wu-sync_ui); a failed refresh is reported, not fatal
- `win_workman_wu_sync_ui_timeout` int (default `300`): Seconds wu-sync_ui waits for the Update Orchestrator to record the new scan
- `win_workman_wu_servicing_report` bool (default `True`): At the end of wu-run, read what component servicing did since the run started (installs, deep cleanups, restarts) into the report; printed when a round failed or was retried, or Windows removed packages from the store meanwhile
- `win_workman_wu_servicing_lines` int (default `60`): Lines of that servicing history kept in the report, the newest
- `win_workman_wu_unpause` bool (default `False`): Resume updates before 'run' (when updates are kept paused between runs)
Notes: Windows Update publishes some updates with DeploymentAction OptionalInstallation: the monthly non-security preview cumulative (Settings shows "Aggiornamento della versione di anteprima (KBxxxxxxx) è disponibile" with "Scarica e installa"), some feature updates (26H2 on 25H2 hosts) and optional drivers. No wu-run profile or wu-run-cat-... reaches them, because win_updates searches with the fixed query "IsInstalled = 0", which implies DeploymentAction='Installation': they do not even show among the found or filtered updates, and wu-run-upgrades reports 0 found. Use wu-scan to list them and wu-run-optional-<category>[+<category>...] to install them, e.g. wu-run-optional-upgrades for the feature update, wu-run-optional-updates for the preview. A category is required on purpose: optional drivers are in the same set. wu-run-optional-upgrades stops at the feature update; chain wu-run after it for the cumulative of the new release. Setting the TargetReleaseVersion policy does not help: on a 25H2 host it hid the 26H2 update from both searches.
