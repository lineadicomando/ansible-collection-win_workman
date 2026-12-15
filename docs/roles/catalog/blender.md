# blender — Blender

Installs Blender from the upstream x64 MSI, one minor series per host.

## Notes

- Every Blender MSI registers as `Blender`, but its `UpgradeCode` changes with each
  minor series: a patch release replaces the installed one in place, a new series
  installs side by side in its own `Blender Foundation\Blender <x.y>` directory.
- Hence `version_like: "<x.y>*"` and `exclusive: true`
  ([pkg_utils](../core/pkg_utils.md)): `on` first uninstalls every machine-wide
  `Blender` of another series, and `info`, `is_present`, `off` see only the current
  one. At a series bump move `version_like` with `version`. `off` uninstalls the
  ProductCode detected on the host (new at every release), never a pinned one.
- The checksum is the `blender-<version>.sha256` published with the release.
- Tested 2026-11-25 on a Windows test VM over the previous series: `on` removed it and
  installed the new one; `off` leaves nothing behind.
