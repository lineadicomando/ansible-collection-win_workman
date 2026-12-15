# googledrive — Google Drive for desktop

Installs Google Drive for desktop (`--silent --skip_launch_new`, `registry`
provider), with a public desktop shortcut and auto-start at logon.

## Actions

| Action | Does |
|---|---|
| `on[-nodep]` | installs [chrome](chrome.md) first, then Drive; sets `HKLM\Software\Google\DriveFS\AutoStartOnLogin` = 1; `nodep` skips Chrome |

## Variables

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_googledrive_desktop_shortcut` | `true` | `%Public%\Desktop\Google Drive.lnk` (to `launch.bat`) |
| `win_workman_googledrive_auto_start` | `true` | `on` writes `AutoStartOnLogin` = 1 |

## Notes

- No version is pinned and the URL always serves the current release, without a
  checksum: every `on` runs the installer again, which returns 1638 (another version
  installed), accepted as success. Drive updates itself.
- `off` leaves the `AutoStartOnLogin` value. With `desktop_shortcut: false` the schema
  has no shortcuts at all, so `off` does not remove one an earlier run created.
