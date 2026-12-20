# laragon — Laragon

Laragon (WAMP edition), machine-wide from the Inno Setup installer with `/ALLUSERS`
and a desktop icon (`/MERGETASKS=desktopicon`), `registry` provider. No variables.

## Notes

- `searchName` is `Laragon*`, without the version: `info`, `on` and `off` find any
  release, so `on` upgrades an older Laragon in place (every release has the same Inno
  AppId, `Laragon_is1`) and `off` removes it. Tested 2026-12-20 with the registry entry
  set back to an 8.8.0.
- The installer runs with `/NOCLOSEAPPLICATIONS`: `on` and `off` first force-close
  every process run from `C:\laragon` (`kill_paths`): Laragon and the servers it started
  (`httpd`, `mysqld`, ...), not those of the same name installed elsewhere. Tested
  2026-12-16 with Laragon and Apache running.
- `off` leaves `C:\laragon` with what Laragon wrote while running (`php.ini`, aliases,
  logs) and whatever is in `www` and `data`: the uninstaller removes only its own
  files.
