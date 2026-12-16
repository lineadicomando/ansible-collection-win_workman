# mysql_workbench — MySQL Workbench

MySQL Workbench CE from the Oracle MSI (`ALLUSERS=1`), `msi` provider, with a public
desktop shortcut. No variables.

## Notes

- `on` installs [`vcredist14`](vcredist14.md) first (runtime requirement);
  `mysql_workbench-on-nodep` skips it.
- `searchName`, shortcut and install path embed the major line (`8.0 CE`); the
  shortcut's icon is the MSI's cached `WBIcon.exe` under
  `%SystemRoot%\Installer\{ProductCode}`. Check both at each bump.
