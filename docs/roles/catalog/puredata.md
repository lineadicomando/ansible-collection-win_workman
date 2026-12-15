# puredata — Pure Data

Installs Pure Data (Pd vanilla) from the upstream NSIS installer (`/S`, `registry`
provider).

## Notes

- `off` runs the registered uninstaller directly (`uninstall_via_helper`).
- The download sets `validate_certs: false` for msp.ucsd.edu. The host publishes no
  digest: the checksum was computed on the downloaded installer (size checked against
  the server's content-length).
- `version` keeps upstream's dash form (`<x.y>-<n>`), which is also the DisplayVersion.
- Full cycle tested 2026-11-25 on a Windows test VM; `off` leaves nothing behind.
