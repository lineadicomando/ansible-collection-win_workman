# Management roles of win_workman

The system, sessions, locks, power, network. Written by tools/fleet_skills.py from roles/*/meta/mcp.yaml: do not edit by hand.

### autocadlt2023: AutoCAD LT 2023

- `autocadlt2023-off`: Uninstall AutoCAD LT 2023 (any locale); autocadlt2023-off-full also clears the 2023 leftovers (Material Library 2023, install directory, licensing logs)
Notes: Removal-only role: "off" is the only supported action and must be spelled out (autocadlt2023-off); win_workman never installs AutoCAD LT 2023. Use it before autocadlt2026, which installs side by side and does not replace older versions. By default the shared Autodesk stack (AdODIS, Access, CER, Identity Manager, AdSSO, Genuine Service) is left in place, because newer releases reuse it. autocadlt2023-off-full additionally clears what is left of the 2023 product family - the Material Library 2023 packages, the emptied install directory and the ACDLT2023 licensing logs - and still does not touch the shared stack.

### autologon: Windows Autologon

- `autologon-on`: Enable automatic logon with specified credentials
- `autologon-off`: Disable automatic logon and clear stored credentials
- `autologon-logon`: Log the account on at the console now, without a restart (autologon with ForceAutoLogon, a logoff of the console session, then the autologon state of before); refuses a user at the console unless win_workman_autologon_replace_session
Variables:
- `win_workman_autologon_user` str: Account for autologon (user or DOMAIN\user); required
- `win_workman_autologon_password` str: Password of the account (vault it); empty for an account without a password
- `win_workman_autologon_allow_admin` bool (default `False`): Allow an account that is an administrator of the host (refused otherwise)
- `win_workman_autologon_restart` bool (default `False`): Restart the host after on/off, only when something changed
- `win_workman_autologon_logon_timeout` int (default `300`): Seconds logon waits for the account's desktop after the logoff
- `win_workman_autologon_replace_session` bool (default `False`): Let logon log off a user found at the console (unsaved work is lost)
Notes: The password is stored as the LSA secret DefaultPassword, decryptable by any administrator of the host. Use a dedicated account and a vaulted password.

### autoshutdown: Automatic Shutdown

- `autoshutdown-on`: Create or update the scheduled task that shuts the host down at the times in win_workman_autoshutdown_schedule (default action). A time passed as task argument, HHMM, means that time on every day and wins over the variable, e.g. autoshutdown-on-1830
- `autoshutdown-off`: Remove the scheduled task
- `autoshutdown-info`: Report the scheduled times, the task state and its last outcome without changing anything
Variables:
- `win_workman_autoshutdown_schedule` str (default `18:30`): A quoted "HH:MM" time for every day, or a list of entries, each a time or a mapping {time: "HH:MM", days: [monday, ...]}; an entry without days applies to every day, a day in no entry has no shutdown. Host local time
- `win_workman_autoshutdown_warning` int (default `60`): Seconds of warning shown to the logged-on user before the shutdown; 0 shuts down at once
- `win_workman_autoshutdown_message` str (default `Spegnimento automatico programmato: salvare il lavoro.`): Text of the warning shown to the logged-on user
- `win_workman_autoshutdown_mode` str (default `always`): always shuts down whoever is logged on. nouser shuts down only when no user session is open in any state (a locked or disconnected session keeps the host on until the next scheduled time): the task runs a script left in C:\ProgramData\win_workman\autoshutdown, which logs each decision
- `win_workman_autoshutdown_task_path` str (default `\win_workman`): Task Scheduler folder of the task, starting with a backslash
- `win_workman_autoshutdown_task_name` str (default `AutoShutdown`): Name of the scheduled task
Notes: Does not install software and does not shut down anything when run: it leaves a scheduled task on the host, which then shuts down on its own with no controller involved. To shut hosts down now use the shutdown role. Per-lab times belong in the inventory group_vars. off removes only the task with the current name and path, so run autoshutdown-off before changing either. During the warning a logged-on user can normally cancel with 'shutdown /a'. A host that was off at the scheduled time does not shut down at the next boot. In nouser mode a host kept on by a session is not retried: list several times in the schedule for that; a host with autologon always has a session. info shows the script's last decisions; its last result is 2 when users kept the host on.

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
Notes: Requires OpenSSH Server to be already installed. Roll out update on one host first, then the lab: a host whose sshd does not come back needs console access. The secure_ssh role it replaced is gone (v0.41.0): use openssh-harden and openssh-unharden, and the win_workman_openssh_* variables.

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

### recent_items: Windows recent items

- `recent_items-info`: Report whether recent items are recorded, and the recorded ones emptied (default action)
- `recent_items-off`: Stop every program and Explorer from recording opened documents (Recent, jump lists, Explorer Home), for every user, and empty those already recorded. Programs started afterwards obey at once, Explorer from each user's next logon
- `recent_items-on`: Remove both policies, giving Windows back its default behaviour
Variables:
- `win_workman_recent_items_clear_on_exit` bool (default `True`): With off, also empty the recent items recorded so far, from the next logon
Notes: Machine-wide Explorer policies (NoRecentDocsHistory, ClearRecentDocsOnExit), users created later included; no logoff forced: a user logged on keeps the old behaviour in Explorer until they log off (logoff-on to have it at once). Lists a program keeps itself (Office, browsers, File > Recent of LibreOffice and VLC) are not touched: libreoffice-history-off and vlc-history-off turn off those two. Pinned Quick Access folders stay.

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

### wol: Wake-on-LAN

- `wol-on`: Send a Wake-on-LAN magic packet to the target host's MAC address
Variables:
- `win_workman_wol_packets` int (default `3`): Magic packets sent, one second apart
- `win_workman_wol_timeout` int (default `300`): Seconds to wait for the host to answer on ansible_port (default 22)
Notes: Runs on the controller, without connecting to the host. Requires ansible_mac in the inventory (fails without it); sends to ansible_broadcast when set, else the default broadcast. Then waits for ansible_host (else the inventory name) on ansible_port (22 when unset).
