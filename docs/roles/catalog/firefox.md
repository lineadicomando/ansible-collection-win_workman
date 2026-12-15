# firefox — Mozilla Firefox

Mozilla Firefox NSIS installer (`registry` provider, `/S`, uninstalled through its
helper), one installer per language. 64-bit; the task argument `32bit` selects the
`win32` build under `%ProgramFiles(x86)%`. Adds a lockdown policy set and profile
removal for every user.

## Actions

| Action | Does |
|---|---|
| `<action>-<lang>` | Any standard action takes a language token from `win_workman_firefox_allowed_langs` (`it`, `de`, `en_GB`, `pt_BR`, …): `firefox-on-de` |
| `privacy-on` | Policies under `HKLM\SOFTWARE\Policies\Mozilla\Firefox`: no Firefox Accounts, profile import, password saving or manager, autofill, telemetry; first-run page `about:blank`; every extension blocked (`ExtensionSettings`); cookies, cache and history cleared on shutdown, locked |
| `privacy-off` | Removes those values; a policy key is removed only when nothing else is left in it |
| `rm-profile` | Kills `firefox.exe`, deletes `AppData\Local` and `AppData\Roaming` `\Mozilla\Firefox` of every local profile |

## Variables

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_firefox_shortcuts` | `false` | Public Desktop and Start Menu shortcuts; `off` removes them whatever the value |
| `win_workman_firefox_shortcut_url` | `""` | URL appended to the shortcut arguments |
| `win_workman_firefox_private` | `false` | Add `--private-window` to the shortcut |
| `win_workman_firefox_kiosk` | `false` | Add `--kiosk` to the shortcut |
| `win_workman_default_lang` | `en_US` (pkg_utils) | Language when neither a token nor detection gives one |

## Notes

- Language: a token in the task string wins; otherwise every action first reads the
  host locale (`pkg_utils` `detect_lang`) and `set_fact`s `win_workman_default_lang`
  when it maps to an allowed language. A `set_fact` beats inventory variables, so
  `win_workman_default_lang` in `group_vars` is ignored on any host whose locale is
  recognised: force a language with the token or `-e`.
- Unlike chrome and edge, the privacy set has no allow/force list for extensions and
  no variable to keep cookies.
