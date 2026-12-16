# winrar — WinRAR

WinRAR, 64-bit self-extracting installer (`registry` provider, `/S`, uninstall through
the helper), one installer per language. No licence key (`rarreg.key`) is deployed:
WinRAR runs as the evaluation version.

## Actions

| Action | Does |
|---|---|
| `<action>-<lang>` | any standard action with a WinRAR language code from `win_workman_winrar_allowed_langs` (`it`, `d`, `fr`, `sc`, `br`, ...; `en` = English): `winrar-on-it` |

## Variables

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_winrar_shortcut_desktop` | `true` | Public Desktop shortcut |
| `win_workman_winrar_shortcut_startmenu` | `true` | all-users Start Menu shortcut |

## Notes

- Language: a token in the task string wins; otherwise every action, `download`
  included, reads the host's system locale, UI languages and culture (so the host must
  be reachable) and maps them through `win_workman_winrar_windows_lang_map` or their
  two-letter base; English when nothing matches. `ro` and `srbcyr` are left out of
  the allowed list because their installers lag behind the others' release.
- After install a script rewrites `HKLM\...\Uninstall\WinRAR archiver` with
  `DisplayName` `WinRAR` and the `ProductVersion` of `WinRAR.exe`, so detection,
  version check and `off` work; `off` deletes that key (`cleanup_registry_key`).
  `searchName` is `WinRAR*`, so a WinRAR installed by hand, whose entry still reads
  `WinRAR x.yy (64-bit)`, is found too (tested 2026-12-16).
- No checksum is pinned for the installers.
