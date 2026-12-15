# zoom — Zoom Workplace

Installs the Zoom Workplace 64-bit machine-wide MSI.

## Notes

- Upstream serves the same filename, `ZoomInstallerFull.msi`, for every release: the
  stored filename carries the version so two releases never share one.
- `version` is the MSI's ProductVersion (three parts, not the four-part release number
  in the URL). The ProductCode changes at every release, so `off` uninstalls the one
  detected on the host: no `product_id` in the schema, which would miss every other
  release.
- Zoom publishes no digest: the checksum is computed on the downloaded MSI.
- Tested 2026-11-25 on a Windows test VM: `on` upgraded an older release in place;
  `off` leaves no directory, service, shortcut or uninstall entry.
