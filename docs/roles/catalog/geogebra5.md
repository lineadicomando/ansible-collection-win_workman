# geogebra5 — GeoGebra Classic 5

Installs the legacy GeoGebra Classic 5 machine-wide from the upstream MSI
(`ALLUSERS=2 /qn`); detected as `GeoGebra 5`. GeoGebra 6: [geogebra](geogebra.md).

## Notes

- The build is the one `download.geogebra.org/package/win-msi` redirects to.
  GeoGebra publishes no digest: the checksum is computed on the downloaded MSI.
- Full cycle tested 2026-11-25 on a Windows test VM; `off` leaves nothing behind.
