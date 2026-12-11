# brave — Brave Browser

Brave Browser, 64-bit system-level install (`registry` provider) from the vendor's
`latest/brave_installer-x64.exe`.

## Variables

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_brave_shortcuts` | `false` | Create the Public Desktop and Start Menu shortcuts; `off` removes them whatever the value |
| `win_workman_brave_shortcut_url` | `""` | URL appended to the shortcut arguments |
| `win_workman_brave_shortcut_no_first_run` | `true` | Add `--disable-search-engine-choice-screen --no-default-browser-check --no-first-run` to the shortcut |

## Notes

- No `version` and no checksum: with no version `on` treats an installed Brave as
  older and runs the installer again at every run. `download` refreshes the stored
  installer when the vendor's is newer.
- `searchName` is `*Brave*`, wide enough to match any program with Brave in its name.
- `off` runs the registered uninstaller with `--force-uninstall`
  (`uninstall_via_helper`; rc 19, returned in non-interactive sessions, counts as
  success), then deletes `BraveSoftware\Brave-Browser` (`cleanup_paths`). Nothing
  closes a running Brave first.
