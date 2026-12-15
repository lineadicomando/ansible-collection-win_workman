# peazip — PeaZip

PeaZip archiver, 64-bit Inno Setup installer (`/VERYSILENT /SUPPRESSMSGBOXES
/NORESTART` for install and uninstall).

## Notes

- Inno registers the entry as `PeaZip <version> (WIN64)`, so `searchName` is
  `PeaZip * (WIN64)`: an exact `PeaZip` never matched.
