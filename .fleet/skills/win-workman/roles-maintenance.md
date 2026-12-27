# Maintenance roles of win_workman

Windows update, image servicing, disk and system repair. Written by tools/fleet_skills.py from roles/*/meta/mcp.yaml: do not edit by hand.

### chkdsk: Check Disk (chkdsk)

- `chkdsk-on`: Run an online scan (chkdsk /scan) on target volumes and report the outcome
- `chkdsk-fix`: Schedule the offline repair that chkdsk-on asks for (Repair-Volume -SpotFix) at the next boot, only on volumes that need it (dirty or not Healthy, as the scan leaves them). Arguments, in any order: restart (chkdsk-fix-restart) restarts the host, then scans again; force schedules a full check on a healthy volume too
- `chkdsk-cancel`: Remove the boot-time check scheduled on target volumes from BootExecute; a volume left dirty is still checked at boot
Variables:
- `win_workman_chkdsk_volumes` list (default `['C']`): Drive letters to scan, repair or cancel
- `win_workman_chkdsk_fix_countdown` int (default `0`): fix: seconds autochk offers to cancel the scheduled check at boot (AutoChkTimeout); 0 asks nothing, so nobody at the PC can skip it
- `win_workman_chkdsk_fix_restart_timeout` int (default `3600`): fix-restart: seconds to wait for the host after the restart (the repair runs before sshd)
Notes: The scan runs at once with the volume in use: no restart, and nothing is scheduled for the next boot. Errors it can fix are repaired online and the task reports changed. The exit code is a Volume.RepairStatus value (5 = fixed online, 13 = needs an offline scan and fix), cross-checked against the volume's dirty bit and health; Repair-Volume -Scan decides only an unknown code or a contradiction. The task fails only when an offline repair is still needed (chkdsk /spotfix or /f), with a msg naming the volume, the status and the files involved: chkdsk-fix-restart repairs them at boot.

### optimize: Disk Optimization

- `optimize-on`: Run disk optimization (TRIM for SSDs, defrag for HDDs) on target volumes
- `optimize-analyze`: Report the fragmentation of the target volumes (media type, total, file and free-space percentages, whether Windows recommends a defragmentation) without defragmenting or trimming anything; never changed. A busy volume is handled as by on (win_workman_optimize_when_busy)
Variables:
- `win_workman_optimize_volumes` list (default `['C']`): Drive letters to optimize
- `win_workman_optimize_defrag` bool (default `False`): Force defragmentation even on SSDs (not recommended)
- `win_workman_optimize_when_busy` str (default `skip`): A volume Windows is already optimizing (ScheduledDefrag running, a defrag.exe on it): skip (neither failed nor changed, the reason in the result), wait (up to win_workman_optimize_wait_timeout, then try; skipped if still busy) or fail
- `win_workman_optimize_wait_timeout` int (default `1800`): Seconds optimize waits for Windows' own optimization with win_workman_optimize_when_busy wait (seen lasting 20-27 minutes)
Notes: There is no 'off'. Without win_workman_optimize_defrag, on lets Windows pick the operation by media type: retrim on SSDs, analysis and defragmentation on HDDs, which can take long; analyze first reads an HDD's fragmentation with nothing moved. The analysis reads Win32_Volume.DefragAnalysis, also on SSDs (where a defragmentation it recommends is not wanted); a virtual disk may show the media type Unspecified.

### sfc: System File Checker (sfc)

- `sfc-on`: Run sfc /scannow to scan and repair protected system files
Variables:
- `win_workman_restart` bool (default `True`): Restart the host, whoever is logged on: before the scan when Windows has a reboot pending, after it when the repair completes at the next boot. false skips both
- `win_workman_sfc_timeout` int (default `3600`): Seconds sfc may take before the host fails, the message saying what component servicing was doing (an automatic repair of Windows, DISM, a servicing session). sfc is not stopped. 0: no limit.
Notes: Reports how many files were repaired and their paths. Does not install software. Consider running 'wim-repair' first for severe corruption. Fails when sfc cannot repair a file and when it did not scan at all, e.g. with a repair pending that needs a restart.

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

### wim: Windows Image (DISM)

- `wim-scan`: Scan the component store for corruption (DISM /ScanHealth) and report how much was detected, the versions of the damaged components (Versions, OlderThanBuild) and the image that may repair them (SuggestedSource, a hint)
- `wim-check`: Default. Check whether the component store is repairable (DISM /CheckHealth), from the flag left by the last scan or repair
- `wim-repair`: Repair the component store (DISM /RestoreHealth), from Windows Update or from a local source
- `wim-history`: Read only: what Windows servicing did to the component store since a date, one line per event from CBS.log, its rotated and archived logs (.cab) and the System and Setup logs: maintenance passes, deep cleanups with the packages they pruned by build, scavenges, update installs, store checks and repairs, reboots with who asked; for each component the last check left damaged, the first log line naming it and the last write of its WinSxS directory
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
- `win_workman_win_iso_user` str (default `{{ ansible_user | default('', true) }}`): Local administrator created by Setup (empty if ansible_user is undefined); build fails if empty
- `win_workman_win_iso_password` str (default `{{ ansible_password | default('', true) }}`): Its password, written in clear into the ISO (empty if ansible_password is undefined); build fails if empty
- `win_workman_win_iso_authorized_key_file` str (default `{{ ansible_ssh_pub_key_path | default('') }}`): Controller public key added to administrators_authorized_keys when the file exists
Notes: Runs on the controller; target exactly one host, which gives the credentials written into the ISO (ansible_user, ansible_password, so the ISO is per lab). With msi or none nothing connects to the host, which may be off. With dism the host must be a reachable Windows PC with about 40 GB free: install.wim goes there and back over SSH and DISM mounts each edition (several minutes each). Long: start it with background=true. Needs 7z, genisoimage, wimlib-imagex and blkid on the controller. The ISO holds the password in clear and is written mode 0600.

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
