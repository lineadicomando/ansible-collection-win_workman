# ntop — NTop

NTop, a `top`-like process viewer for the Windows console (not ntopng). `portable`
provider: one `NTop.exe` into `C:\PortableApps\NTop`, added to the system `PATH`.
`on` installs [`vcredist14`](vcredist14.md) first.

## Notes

- No checksum is pinned, so the portable marker records the URL: a bump of the URL
  reinstalls. `download` fetches the file again only when the remote one is newer than
  the stored copy: going back to an older release means deleting `NTop.exe` from
  `win_workman_storage_path`.
