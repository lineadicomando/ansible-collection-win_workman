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
| `win_workman_googledrive_auto_start` | `true` | `on` writes `AutoStartOnLogin` = 1; `false` removes a value an earlier `on` wrote |

## Notes

- No version is pinned and the URL always serves the current release, without a
  checksum: `on` runs the installer only when its `ProductVersion` is newer than the
  installed `DisplayVersion`
  ([pkg_utils](../core/pkg_utils.md#installer-version-check-no-version-version_file));
  rc 1638 (another version installed) counts as success. Drive updates itself.
- `off`: the Drive uninstaller deletes `HKLM\Software\Google\DriveFS` with
  `AutoStartOnLogin` (`off` removes the value anyway, for a Drive removed by hand) and
  leaves `C:\Program Files\Google\Drive File Stream` with its file system driver,
  deleted at the next reboot (`PendingFileRenameOperations`). Tested 2026-12-20 with
  135.0.1.0. Until that reboot the installer refuses to run again: `on` right after
  `off` fails with rc 1610 (seen 2026-12-20; after `restart` it installs).
- `desktop_shortcut: false` keeps the shortcut in the schema with
  `shortcuts_create: false`: `on` does not create it, `off` still removes one an
  earlier run created.
