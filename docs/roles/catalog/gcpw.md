# gcpw — Google Credential Provider for Windows

GCPW enterprise MSI (`registry` provider, `/quiet`), Google's current release (no
version, no checksum), 64-bit; the task argument `32bit` selects the x86 MSI. Lets
users sign in to Windows with a Google Workspace account of the allowed domains. `on`
installs Chrome first and may restart the host.

## Actions

| Action | Does |
|---|---|
| `on[-nodep]` | Fails at once unless `win_workman_gcpw_domains_allowed_to_login` starts with a valid domain; installs `chrome` (not with `nodep`), then GCPW; writes `HKLM\SOFTWARE\Google\GCPW\domains_allowed_to_login`; restarts the host when the MSI changed something |
| `off` | Uninstalls GCPW, then deletes `HKLM\SOFTWARE\Google\GCPW` and restarts the host (both only when GCPW was installed); Chrome stays |

## Variables

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_gcpw_domains_allowed_to_login` | `""` | **Required for `on`.** Comma-separated Google Workspace domains allowed to sign in (`example.com,staff.example.com`) |

## Notes

- Chrome is installed because it is the only browser that inherits the Google session
  GCPW opens at sign-in. The `32bit` token reaches the chrome role too.
- The domain check matches only the start of the value against
  `^[a-zA-Z0-9][a-zA-Z0-9\-]*\.[a-zA-Z]{2,}`: later entries are not validated.
- With no version pinned, `on` runs the MSI only when it is newer than the installed
  GCPW ([pkg_utils](../core/pkg_utils.md#installer-version-check-no-version-version_file));
  `domains_allowed_to_login` is written at every `on`, so a changed list reaches the
  host without a reinstall. A restart follows only an install or upgrade.
- GCPW needs network access to Google's authentication servers at sign-in.
