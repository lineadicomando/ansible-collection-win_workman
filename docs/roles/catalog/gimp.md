# gimp — GIMP

Installs GIMP 3 machine-wide from the upstream Inno Setup installer (`registry`
provider, `/ALLUSERS`, desktop icon).

## Notes

- download.gimp.org publishes no checksum next to the installer: the sha256 comes
  from `gimp_versions.json` in the gimp-web repository.
- Full cycle tested 2026-11-25 on a Windows test VM; `off` leaves nothing behind.
