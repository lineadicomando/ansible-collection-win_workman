# geogebra — GeoGebra Calculator Suite (Classic 6)

Installs GeoGebra 6 machine-wide from the upstream MSI (`ALLUSERS=2 /qn`); detected
as `GeoGebra Classic`. Classic 5: [geogebra5](geogebra5.md).

## Notes

- The build is the one `download.geogebra.org/package/win-msi6` redirects to.
  GeoGebra publishes no digest: the checksum is computed on the downloaded MSI.
- Full cycle tested 2026-11-25 on a Windows test VM; `off` leaves nothing behind.
