# tinycad — TinyCAD

Installs TinyCAD (schematic capture) as a `portable` package: the upstream installer
is extracted with 7-Zip into `<win_workman_portable_path>\TinyCAD`, with a shortcut
on the public desktop. No uninstall entry is registered.

## Notes

- The role uses the `-x64` installer: the plain one is universal and carries both
  `app-64.7z` and `app-arm64.7z`, which the extraction lays over each other, at twice
  the download.
- The checksum is the asset digest of the GitHub release.
- Tested 2026-11-25 on a Windows test VM: `on` replaced an older release in place;
  `off` leaves nothing behind.
