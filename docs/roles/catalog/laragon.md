# laragon — Laragon

Laragon (WAMP edition), machine-wide from the Inno Setup installer with `/ALLUSERS`
and a desktop icon (`/MERGETASKS=desktopicon`), `registry` provider. No variables.

## Notes

- `searchName` embeds the short version (`Laragon <short_version>`): `info` and `off`
  recognise only the release the role pins, so an older Laragon reads as absent. `on`
  then runs the installer anyway, which upgrades in place: every release has the same
  Inno AppId (`Laragon_is1`).
- The installer runs with `/NOCLOSEAPPLICATIONS`: `on` and `off` first force-close
  every process run from `C:\laragon` (`kill_paths`): Laragon and the servers it started
  (`httpd`, `mysqld`, ...), not those of the same name installed elsewhere. Tested
  2026-12-16 with Laragon and Apache running.
- `off` leaves `C:\laragon` with what Laragon wrote while running (`php.ini`, aliases,
  logs) and whatever is in `www` and `data`: the uninstaller removes only its own
  files.
