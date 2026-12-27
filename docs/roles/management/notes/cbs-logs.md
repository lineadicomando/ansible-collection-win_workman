# CBS and servicing logs — field notes

What `pkg_utils/files/servicing_state.ps1` and `cbs_history.ps1` (`wim-history`, the
`wu-run` report) rely on in the logs of Windows servicing, read on VMs (2026-12-16,
2026-12-18 at 26200.10251, 2026-12-27 at 26200.6584); see
[system-tools](../system-tools.md). Not needed to run the roles.

- columns are padded (`Maint: processing started.  Client: CbsTask, Session: …`, two
  spaces): match with `\s+`;
- a maintenance pass: `Maint: processing started. Client: <C>, Session: <S>` …
  `Maint: begin|end <step>` (deep clean, drain catalogs, archive logs, scavenge) …
  `Maint: Deepclean: Trying to prune|uninstall package <P>` (a package may be both),
  then `packages pruned: <n>`, `packages removed: <n>` … `Maint: completed, …
  used space change: <n> KiB` (bytes freed wrap as an unsigned 64-bit number before
  the division: just under 2^54) … `Maint: processing complete. Session: <S>.`;
  each package it removes is an `Exec: Processing started` session of the same client;
- an install: `Exec: Processing started. Client: <C>, Session: <S>, Package: <P>` until
  `Exec: Processing complete. Session: <S>, Package: <P>` or `Session: <S> finalized`;
- `CbsPersist_*.cab` holds a file named `.cab` that is either another cabinet or the
  plain log (both seen): test the `MSCF` signature; rotated `CbsPersist_*.log` also
  exist uncompressed;
- the Setup log writes a 1/2 pair per package the deep cleanup removes (client
  `CbsTask`): hundreds of lines;
- registry: `SideBySide\LastSuccessfullScavenge` (FILETIME), CBS
  `LastDeferrableMaintenanceTime`;
- a store check (DISM ScanHealth or RestoreHealth): `Exec: Session processing
  started.  Client: Manual, Session(DISM Package Manager Provider Store Corruption
  Detect/Repair): <S>`, then one `(p)<TAB>CSI Payload Corrupt<TAB>(n)<TAB>…<component>\<file>`
  line per damaged file (a CBS line), then the summary: `Total Detected Corruption:<TAB><n>`
  … `Total Repaired Corruption:<TAB><n>`; Setup 1013/1014/1015 give the same totals;
- a component is named as its WinSxS directory
  (`amd64_microsoft-windows-winver_31bf3856ad364e35_10.0.26100.1_none_<hash>`, a long
  name cut as `w..ows`) or as an identity, in two forms: `Microsoft-Windows-winver,
  version 10.0.26100.1, arch amd64, nonSxS, pkt {…}` (CSI `[SR]` lines of sfc) and
  `<Name>, Culture=…, Version=<v>, PublicKeyToken=…, ProcessorArchitecture=<a>`; the
  case differs from the directory;
- for a file deleted from a WinSxS directory, ScanHealth writes the CSI line
  `Warning: Unable to repair payload file ([l:n]'<file>') for component ([l:n]'<directory>')
  from backups directory` before the `CSI Payload Corrupt` lines; deleting the file
  changes the directory's last write time, the hard link elsewhere (System32) stays.

## A Repairable store on a test VM

Delete one file of a component from `C:\Windows\WinSxS\<component>\` (`takeown /F` and
`icacls /grant` on that file only, never `/R`): the hard link elsewhere (System32)
stays, so Windows runs on, and the next ScanHealth reports it (`CSI Payload Corrupt`,
Repairable). `sfc /verifyfile=<the System32 copy>` before the scan adds an `[SR]` line
naming the component as an identity. Revert the VM afterwards: a repair needs a
source holding that very version.
