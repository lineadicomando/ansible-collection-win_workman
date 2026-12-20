# brave — Brave Browser

Brave Browser, 64-bit system-level install (`registry` provider) of the vendor's
latest build.

## Variables

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_brave_shortcuts` | `false` | Public Desktop and Start Menu shortcuts; `off` removes them whatever the value |
| `win_workman_brave_shortcut_url` | `""` | URL appended to the shortcut arguments |
| `win_workman_brave_shortcut_no_first_run` | `true` | Add `--disable-search-engine-choice-screen --no-default-browser-check --no-first-run` |

## Notes

- No `version` and no checksum: `download` refreshes the stored installer when the
  vendor's is newer, and `on` runs it only when its `ProductVersion` is newer than the
  installed `DisplayVersion`
  ([pkg_utils](../core/pkg_utils.md#installer-version-check-no-version-version_file)).
- `searchName` is `*Brave*`, wide enough to match any program with Brave in its name.
- `off` runs the registered uninstaller with `--force-uninstall`
  (`uninstall_via_helper`; rc 19, returned in non-interactive sessions, counts as
  success), then deletes `BraveSoftware\Brave-Browser`. A running Brave is closed
  first (`kill_processes`; also before an install that has work to do): unsaved work
  is lost. Tested 2026-12-20 with Brave running.
