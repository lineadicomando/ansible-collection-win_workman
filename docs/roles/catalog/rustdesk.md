# rustdesk — RustDesk

RustDesk remote desktop client, x64 MSI (no `provider`: `win_package` picks `msi` from
the file). No server, ID or password is configured.

## Notes

- The schema `version` carries a build number the release tag lacks: at a bump take
  it from the `DisplayVersion` of the uninstall entry, not from the tag.
