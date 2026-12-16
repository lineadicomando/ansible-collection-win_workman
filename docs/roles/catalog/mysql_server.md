# mysql_server — MySQL Server

MySQL Server from the Oracle MSI, `msi` provider, detected as `MySQL Server 9*` (an
8.x install is not seen). Files only: no instance, service or data directory is
configured. No variables.

## Notes

- `on` installs [`vcredist14`](vcredist14.md) first (runtime requirement);
  `mysql_server-on-nodep` skips it.
- `uninstall_before_upgrade: true`: the MSIs do not upgrade in place across versions.
