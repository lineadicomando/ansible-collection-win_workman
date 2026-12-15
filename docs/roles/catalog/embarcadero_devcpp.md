# embarcadero_devcpp — Embarcadero Dev-C++

Embarcadero Dev-C++ with its bundled TDM-GCC, from the 32-bit NSIS installer,
`registry` provider. No variables. Maintained alternative:
[redpanda_cpp](redpanda_cpp.md).

## Notes

- On x64 it lands in `%ProgramFiles(x86)%\Embarcadero\Dev-Cpp`, where the schema's
  shortcut points.
- After install, the desktop link the installer puts in the connecting account's
  profile is deleted; the schema creates `%Public%\Desktop\Embarcadero Dev-C++.lnk`
  for everyone instead.
- `off` runs the NSIS uninstaller (`uninstall_via_helper`), then removes the
  uninstall key (`cleanup_registry_key`), the public desktop link, the Start Menu
  folder and the install directory under both Program Files paths.
- Shares the `DevCpp.*` file associations with `orwell_devcpp` and `redpanda_cpp`:
  whichever is installed last owns them.
