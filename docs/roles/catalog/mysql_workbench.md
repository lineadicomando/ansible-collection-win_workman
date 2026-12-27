# mysql_workbench — MySQL Workbench

MySQL Workbench CE from the Oracle MSI (`ALLUSERS=1`), `msi` provider, with a public
desktop shortcut. No variables.

## Notes

- `on` installs [`vcredist14`](vcredist14.md) first (runtime requirement);
  `mysql_workbench-on-nodep` skips it.
- `searchName`, shortcut and install path embed the major line (`8.0 CE`): check them
  at each bump.
- `off` also deletes the program folder: the MSI leaves the Python bytecode compiled at
  install time (`__pycache__`).
