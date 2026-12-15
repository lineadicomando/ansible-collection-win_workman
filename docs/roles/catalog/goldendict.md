# goldendict — GoldenDict-ng

Installs GoldenDict-ng, the maintained fork of GoldenDict, from the upstream NSIS
installer (`/S`, `registry` provider), plus a public desktop shortcut (the installer
makes only a Start Menu one).

## Actions

| Action | Does |
|---|---|
| `on[-nodep]` | installs [vcredist14](vcredist14.md) first (MSVC runtime), then GoldenDict-ng; `nodep` skips the dependency |

## Notes

- Each upstream release ships two installers built against different Qt versions;
  the role uses the Qt 6.8 one.
- `off` runs the registered uninstaller directly (`uninstall_via_helper`), which
  leaves its Start Menu folder behind: it is in `cleanup_paths`.
- No offline dictionaries are shipped: out of the box only the online sources
  (Wikipedia, Wiktionary, web sites) answer. Settings and indexes are per-user, under
  `%APPDATA%\GoldenDict`; `content\defconfig` in the install directory is the template
  for users with no configuration yet, not managed by the role.
- The checksum is the asset digest of the GitHub release.
- Full cycle tested 2026-11-25 on a Windows test VM; `off` leaves nothing behind.
