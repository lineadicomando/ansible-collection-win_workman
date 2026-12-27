# OpenSSH Server (`openssh`)

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md). The role and
the reasoning behind `update` are in `docs/roles/management/openssh.md`.

## `openssh-update`: first run on a production host

**Priority:** P2 — tested on a VM only; it touches the one service every run depends on  
**Status:** waiting on upstream: `10.4.0.0p1-Preview` (2026-10-20) is still the latest
release and the pinned one (checked 2026-12-27); every failure path is
tested on a VM (2026-12-27)

Tested 2026-11-15 (`22ec497`) on a Windows 11 VM, MSI 10.0.0.0 → 10.4.0.0: upgrade
through the dispatcher, second run a no-op, `sshd_config`,
`administrators_authorized_keys` and `DefaultShell` kept, a capability host refused.
Tested 2026-12-27 on the MSI test VM, all with `sshd_config`, keys and `DefaultShell`
kept:

- a jump 9.8.3.0 → 10.4.0.0 (same UpgradeCode), ~13 s, second run a no-op;
- an `msiexec` failing midway (a directory where 10.4 installs `sshd-auth.exe`): 1603,
  Windows Installer back to 9.8.3 with all its files, `sshd` running, the play failing
  on the outcome with the error. A Deny ACE on a file does not make it fail: Windows
  Installer replaces the file anyway;
- an `sshd` that does not come back (port 22 held by another process, the play's
  sessions gone): `wait_for_connection` times out after `up_timeout`, the rescue names
  the console, `result.json` and `msiexec.log`; once `sshd` is started again,
  `result.json` reads `service_state: Stopped` with the error `update.ps1` now adds.

Found and fixed then: `programdata-ssh` (the backup of `C:\ProgramData\ssh`, host
private keys included) stayed in the update directory after every run, and a run cut
short left the scheduled task and the MSI behind; both are now removed, also by an
`update` that finds the host up to date. No production host has an MSI install yet.

At the next release: bump `roles/openssh/vars/main/msi.yaml` (release tag, MSI name,
sha256; the two MSIs must share their UpgradeCode), run it on a VM with the previous
MSI (the project repo builds one with `test_vm_openssh_msi`), then one lab PC, then
the lab.
