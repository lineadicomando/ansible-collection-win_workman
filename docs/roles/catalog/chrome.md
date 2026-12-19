# chrome — Google Chrome

Google Chrome Enterprise MSI (`registry` provider), 64-bit; the task argument `32bit`
(`chrome-on-32bit`) selects the x86 MSI under `%ProgramFiles(x86)%`. Adds a lockdown
policy set and profile removal for every user.

## Actions

| Action | Does |
|---|---|
| `privacy-on` | Policies under `HKLM\SOFTWARE\Policies\Google\Chrome`: no sign-in, sync, extra profiles, profile picker, guest mode, first-run and import wizard, password manager, autofill, metrics; extension blocklist `*`, allow/force lists; cache and history (and cookies, see variables) cleared on exit |
| `privacy-off` | Removes those values; a policy key is removed only when nothing else is left in it |
| `profile-rm` | Kills `chrome.exe`, deletes `AppData\Local\Google\Chrome` of every local profile, removes desktop shortcuts to `chrome.exe` with `--profile-directory` |

## Variables

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_chrome_shortcuts` | `false` | Public Desktop and Start Menu shortcuts; `off` removes them whatever the value |
| `win_workman_chrome_shortcut_url` | `""` | URL appended to the shortcut arguments |
| `win_workman_chrome_shortcut_no_first_run` | `true` | Add `--disable-search-engine-choice-screen --no-default-browser-check --no-first-run` |
| `win_workman_chrome_block_extensions` | `true` | `privacy-on` sets `ExtensionInstallBlocklist = *`; `false` removes blocklist and allowlist |
| `win_workman_chrome_extension_allowlist` | `[]` | With extensions blocked, Web Store IDs users may still install |
| `win_workman_chrome_extension_forcelist` | `[]` | Extensions installed for every user, not removable, blocked or not; an ID or `<id>;<update URL>` |
| `win_workman_chrome_clear_site_data_on_exit` | `true` | Also clear cookies and site data on exit; `false` keeps Google sign-ins and offline data |

## Notes

- Google Docs Offline (`ghbmnnjooekpmoecnnnilnnbdlolhkhi`) is the usual list entry:
  the context-menu copy and paste in Docs and Sheets relies on it.
- List policies are written as values `1..n` and values past `n` dropped; an empty
  list removes the subkey, so a shorter list leaves nothing stale.
- No version and no checksum: the MSI is Google's current one, refreshed by
  `download` when Google's is newer. Google Updater moves Chrome past it, sometimes
  leaving no uninstall entry: `version_file` is `chrome.exe`, so `on` skips an MSI
  that is not newer instead of failing with rc 1603, and does not kill `chrome.exe`
  then. A Chrome found only that way cannot be removed by `off`
  ([pkg_utils](../core/pkg_utils.md#installer-version-check-no-version-version_file)).
- `off` also deletes the `Google\Chrome` program directory (`cleanup_paths`).
