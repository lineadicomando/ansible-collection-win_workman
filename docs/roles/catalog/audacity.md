# audacity — Audacity 4

Installs Audacity 4.x from the upstream x86_64 MSI (the arm64 MSI is not covered),
under `%ProgramFiles%\Audacity 4`, and removes older releases on the way.

## Actions

| Action | Does |
|---|---|
| `on` | uninstalls every superseded release (1.x–3.x), then installs or upgrades 4.x |

## Notes

- 4.0 is the first MSI release; 3.x and earlier are Inno Setup packages
  (`Audacity_is1`, version in the DisplayName, under `%ProgramFiles%\Audacity`). The
  MSI's DisplayName is its ProductName (`Audacity 4.x`), hence `searchName: "Audacity
  4*"`.
- The MSI's WiX `MajorUpgrade` replaces a 4.x build in place, but its `UpgradeCode`
  covers only the 4.x line: a 3.x install would stay side by side. So `on` first runs
  `pkg_utils/pkg_act_off` with a throwaway schema for each glob of
  `win_workman_audacity_superseded_searchnames` (`Audacity 1*`, `2*`, `3*`), through
  the Inno uninstaller with `win_workman_audacity_superseded_uninstall_args`. A glob
  matching nothing is a no-op. Both lists are in `vars/main.yaml`; add `"Audacity 4*"`
  when a 5.x line supersedes this one.
- The Inno uninstaller deletes only what it registered: on a real lab workstation six
  files survived (Nyquist plug-ins carried over from older releases,
  `mod-script-pipe.dll`, `lib-cloud-upload.dll`, `README.txt`), and pkg_utils removes
  a leftover directory only when nothing but `unins*` remains. The throwaway schema
  therefore lists `%ProgramFiles%\Audacity` and `%ProgramFiles(x86)%\Audacity` as
  `cleanup_paths`, run only after an actual uninstall. It takes the whole directory:
  a Nyquist plug-in a teacher added by hand must be put back under the 4.x tree.
- `off` removes only 4.x: removing older releases is a property of installing.
- The MSI declares no `ALLUSERS`, so on its own it puts the desktop and Start Menu
  shortcuts in the profile of whoever runs it (over SSH, the Ansible account). The
  role passes `ALLUSERS=1`, which moves them to `%Public%\Desktop` and `%ProgramData%`
  (verified on a test VM). The schema declares no shortcuts of its own.
- Full cycle tested 2026-11-25 on a Windows test VM; `off` leaves no directory,
  shortcut or uninstall entry.
