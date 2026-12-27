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
Tested 2026-12-27 on the MSI test VM: a jump 9.8.3 → 10.4, an `msiexec` failing
midway (rollback), an `sshd` that does not come back; how, in
[notes/openssh.md](../roles/management/notes/openssh.md).

Found and fixed then: `programdata-ssh` (the backup of `C:\ProgramData\ssh`, host
private keys included) stayed in the update directory after every run, and a run cut
short left the scheduled task and the MSI behind; both are now removed, also by an
`update` that finds the host up to date. No production host has an MSI install yet.

At the next release: bump `roles/openssh/vars/main/msi.yaml` (release tag, MSI name,
sha256; the two MSIs must share their UpgradeCode), run it on a VM with the previous
MSI (the project repo builds one with `test_vm_openssh_msi`), then one lab PC, then
the lab.
