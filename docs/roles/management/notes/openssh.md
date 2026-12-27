# openssh — field notes

Tests behind [`openssh-update`](../openssh.md#update); not needed to run the role.

## Failure paths, tested 2026-12-27

On a Windows 11 VM with OpenSSH from the MSI, `sshd_config`, keys and `DefaultShell`
kept in every case:

- **Jump of releases** (9.8.3.0 → 10.4.0.0, same UpgradeCode `{9E9D0D93-…}`): ~13 s,
  second run a no-op; 10.4 adds `sshd-auth.exe`.
- **`msiexec` failing midway**: 1603, Windows Installer back to the previous release
  with all its files, `sshd` running, the play failing on the outcome. To provoke it,
  create a *directory* where the new release installs a file the old one lacks
  (`C:\Program Files\OpenSSH\sshd-auth.exe` over 9.x). A Deny ACE on an existing
  file does not make it fail: Windows Installer replaces the file anyway.
- **`sshd` not back**: a SYSTEM task holds port 22 (IPv4 and IPv6 `TcpListener`)
  from the moment `update.ps1` stops `sshd`. The play's sessions were already gone
  by then; `wait_for_connection` times out ("banner exchange") after `up_timeout`,
  the rescue names the console, `result.json` and `msiexec.log`. `Start-Service`
  returned without an error although `sshd` exited at once: `update.ps1` now looks
  again 3 s later and records the error.

To go back to an older MSI on a test VM: uninstall the current product and install
the old MSI from a SYSTEM scheduled task (not over the SSH session it would cut),
saving and restoring `C:\ProgramData\ssh` and `HKLM\SOFTWARE\OpenSSH`; a 9.x MSI
refuses to install over 10.x.
