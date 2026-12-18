# libreoffice — LibreOffice

Installs LibreOffice from the TDF x64 MSI: Still branch (the one TDF recommends for
institutions) by default, Fresh on request.

## Actions

| Action | Does |
|---|---|
| `<action>-fresh` | any standard action on the Fresh branch (`libreoffice-on-fresh`, `libreoffice-info-fresh`) |
| `noupdate` | turns off LibreOffice's own update check and updater (machine policies, locked in Tools > Options) and disables the Maintenance Service; `on` runs it too |
| `rm_data` | force-closes `soffice.bin` and deletes `AppData\Roaming\LibreOffice` in every local profile (resets per-user settings) |

## Notes

- Versions and checksums of both branches are in `vars/main.yaml`, keyed `still` /
  `fresh`. TDF publishes only a detached GPG signature: the pinned sha256 are those of
  MSIs whose `.asc` verifies against the LibreOffice Build Team key (fingerprint in
  `vars/main.yaml`).
- `searchName` matches any release (`LibreOffice [0-9]*.[0-9]*.[0-9]*.[0-9]*`): every
  LibreOffice MSI shares one UpgradeCode, so a new version replaces the installed one
  and `on` must see it to upgrade. Four dotted numbers keep out the help packs.
  Still and Fresh therefore cannot be installed side by side.
- The Online Update feature installs the *LibreOffice Maintenance Service*
  (`update_service.exe`), which the MSI never removes (its `uninstall_updateservice`
  action cannot run under `REMOVE=ALL`). `off` deletes the service and its
  `HKLM\SOFTWARE\LibreOffice\MaintenanceService` key (the parent too if empty), and
  `cleanup_paths` removes `%ProgramFiles%\LibreOffice`. The feature is not left out
  at install time: with `REMOVE=gm_o_Onlineupdate` the MSI installs nothing on a new
  product (unnamed features keep their absent state), and `ADDLOCAL=ALL` would add
  every optional feature.
- LibreOffice is updated by `on`, so its own updates are turned off. Two mechanisms
  check for them: the `UpdateCheck` job (notice, optional download) and the MAR
  updater (`org.openoffice.Office.Update/Update/Enabled`), whose `updater.exe` asks a
  standard user for an administrator's credentials. `noupdate` writes `false` with
  `Final=1` for `Update/Enabled`, `AutoCheckEnabled` and `AutoDownloadEnabled` under
  `HKLM\SOFTWARE\Policies\LibreOffice` (LibreOffice's Windows registry layer, the
  same as its ADMX templates): every user, profiles created later included, and the
  options are greyed out with a padlock. It also disables the Maintenance Service
  (an MSI upgrade or repair sets it back to Manual). `on` applies it after every run,
  installed or not; `win_workman_libreoffice_noupdate: false` leaves both alone.
  `off` removes exactly those policy keys (and the keys above them left empty).
  The *Check now* button in Online Update stays active.
- Tested 2026-11-25 on a Windows test VM: `on` upgraded Still in place, `off` left no
  service, registry key, directory, shortcut or uninstall entry; Fresh was upgraded
  and removed in an earlier run.
- How to read the effective configuration on a host: [notes](notes/libreoffice.md).
- `noupdate` tested 2026-12-18 on a Windows test VM (Still 26.2.7): settings read
  `false` through the configuration API with the policies and `true` without, the
  three options greyed out with a padlock, `on` over an installed and a new product,
  second run unchanged, `off` left no policy key.
