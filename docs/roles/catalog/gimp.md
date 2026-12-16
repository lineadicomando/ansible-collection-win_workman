# gimp — GIMP

Installs GIMP 3 machine-wide from the upstream Inno Setup installer (`registry`
provider, `/ALLUSERS`, desktop icon).

## Notes

- download.gimp.org publishes no checksum next to the installer: the sha256 comes
  from `gimp_versions.json` in the gimp-web repository.
- Full cycle tested 2026-11-25 on a Windows test VM; `off` leaves nothing behind.
- No pinned `product_id`: `off` removes the entry `searchName` (`*GIMP*`) finds, the
  highest version. A pinned `GIMP-3_is1` made `off` target GIMP 3 on a host with GIMP
  2.10 (`GIMP-2_is1`).
- The installer runs with `/NOCLOSEAPPLICATIONS`: `on` and `off` first force-close
  every process run from `%ProgramFiles%\GIMP 3` (`kill_paths`: `gimp-3.2.exe` and its
  plug-ins; unsaved work is lost). Tested 2026-12-16 with GIMP open.
