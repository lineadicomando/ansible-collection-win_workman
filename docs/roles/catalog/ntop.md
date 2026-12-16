# ntop — NTop

NTop, a `top`-like process viewer for the Windows console (not ntopng). `portable`
provider: one executable in `C:\PortableApps\NTop`, added to the system `PATH`. `on`
installs [`vcredist14`](vcredist14.md) first (`ntop-on-nodep` skips it).

## Notes

- No checksum is pinned, so the portable marker records the URL: a URL bump
  reinstalls. `download` fetches again only when the remote file is newer than the
  stored one: going back to an older release means deleting `NTop.exe` from
  `win_workman_storage_path`.
