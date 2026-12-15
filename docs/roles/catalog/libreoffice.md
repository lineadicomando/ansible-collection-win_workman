# libreoffice — LibreOffice

Installs LibreOffice from the TDF x64 MSI: Still branch (the one TDF recommends for
institutions) by default, Fresh on request.

## Actions

| Action | Does |
|---|---|
| `<action>-fresh` | any standard action on the Fresh branch (`libreoffice-on-fresh`, `libreoffice-info-fresh`) |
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
- Tested 2026-11-25 on a Windows test VM: `on` upgraded Still in place, `off` left no
  service, registry key, directory, shortcut or uninstall entry; Fresh was upgraded
  and removed in an earlier run.
