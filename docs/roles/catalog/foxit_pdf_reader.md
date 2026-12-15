# foxit_pdf_reader — Foxit PDF Reader

Installs Foxit PDF Reader from the 64-bit multilingual (L10N) installer (`/quiet`,
`registry` provider), a per-machine WiX Burn bundle wrapping an MSI. `off` uses a
custom uninstall.

## Notes

- Both the bundle and the MSI register as `Foxit PDF Reader`. Removing the MSI alone
  left the bundle entry behind: `info`/`is_present` still reported Foxit after `off`,
  and a later `on` never reinstalled it. So `off`, after `kill_processes` has closed
  `FoxitPDFReader`, runs a `before_uninstall_ps_script` (in `vars/main.yaml`) calling
  the bundle's `QuietUninstallString` (its copy under `ProgramData\Package Cache`):
  Burn removes the MSI, its own registration and the cache. With no bundle entry (an
  MSI installed alone) it runs `msiexec /x`. pkg_utils' own uninstall step then finds
  nothing; `cleanup_paths` drops the install directory.
- The script waits on the uninstaller process only (10 minutes at most), not with
  `Start-Process -Wait`, which waits for the whole job object and can hang on a
  leftover child.
- Foxit publishes no digest: the checksum is computed on the downloaded installer;
  `version` is its ProductVersion.
- Full cycle tested 2026-11-25 on a Windows test VM; `off` leaves no uninstall entry,
  directory, Package Cache copy, service, scheduled task or shortcut.
