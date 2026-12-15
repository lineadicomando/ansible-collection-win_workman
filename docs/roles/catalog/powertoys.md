# powertoys — Microsoft PowerToys

Microsoft PowerToys, x64 per-machine WiX Burn bundle (`-silent`; uninstall through the
helper with `/quiet`).

## Notes

- The bundle registers two uninstall entries: the MSI, `PowerToys (Preview)`, and the
  bundle, `PowerToys (Preview) x64`, whose uninstaller is its copy under
  `%ProgramData%\Package Cache`. The role detects the bundle and runs that uninstaller,
  so Burn removes the MSI, its own registration and the caches. Detecting the MSI made
  `off` remove only the MSI and leave PowerToys listed under Apps.
- The cached WebView2 bootstrapper (about 2 MB) stays after `off`: Burn keeps
  prerequisites other software may share.
