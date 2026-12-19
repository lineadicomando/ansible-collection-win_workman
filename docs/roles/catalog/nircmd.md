# nircmd — NirCmd

NirSoft NirCmd, `portable` provider: the x64 zip extracted with 7-Zip into
`C:\PortableApps\NirCmd`, added to the system `PATH`.

## Notes

- NirSoft serves only the latest release, at an unversioned URL. The schema pins its
  sha256, which also goes into the portable marker: a bump of the checksum reinstalls
  the hosts at the next `on`. When NirSoft publishes a new release, `download` fails
  with a checksum mismatch until the role is bumped (skill `win-workman-pkg-update`).
