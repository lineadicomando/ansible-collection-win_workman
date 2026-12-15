# opera — Opera Browser

Opera, 64-bit system-level install (`registry` provider, `/allusers=1`) under
`%ProgramFiles%\Opera`, pinned with a checksum.

## Variables

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_opera_shortcuts` | `false` | Public Desktop and Start Menu shortcuts (`Browser Opera.lnk`); `off` removes them whatever the value |
| `win_workman_opera_shortcut_url` | `""` | URL appended to the shortcut arguments |
| `win_workman_opera_shortcut_no_first_run` | `true` | Add `--disable-search-engine-choice-screen --no-default-browser-check --no-first-run` |

## Notes

- The registered `UninstallString`, `opera.exe /uninstall`, exits at once with rc 0
  and removes nothing, whatever the arguments. So `off`, once `kill_processes` has
  closed `opera` and `opera_autoupdate`, runs the real uninstaller
  (`before_uninstall_ps_script`): `installer.exe --uninstall --runimmediately
  --deleteuserprofile=0` from the versioned subfolder named by
  `installation_status.json` (else the highest one holding an `installer.exe`),
  waits up to 60 s for the `Opera Stable*` entry to go, and fails if it stays or rc
  is not 0. The pkg_utils uninstall step then finds nothing; `cleanup_paths` takes
  the files left. The scheduled autoupdate tasks go with it.
- The script waits on the installer process only (`WaitForExit`, 120 s): with
  `Start-Process -Wait` it waited for a process the uninstaller leaves running and
  never returned.
