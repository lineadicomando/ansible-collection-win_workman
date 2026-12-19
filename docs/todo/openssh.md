# OpenSSH Server (`openssh`)

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md). The role and
the reasoning behind `update` are in `docs/roles/management/openssh.md`.

## `openssh-update`: first run on a production host

**Priority:** P2 — tested on a VM only; it touches the one service every run depends on  
**Status:** waiting on upstream: `10.4.0.0p1-Preview` (2026-10-20) is still the latest
release and the pinned one (checked 2026-12-19 at v0.40.0)

Tested 2026-11-15 (`22ec497`) on a Windows 11 VM, MSI 10.0.0.0 → 10.4.0.0: upgrade
through the dispatcher, second run a no-op, `sshd_config`,
`administrators_authorized_keys` and `DefaultShell` kept, a capability host refused,
sshd down ~3 s with the play's session surviving. Not tested: an `msiexec` failure
(rollback, then sshd started again), an sshd that does not come back (fails after
`win_workman_openssh_update_up_timeout`; console needed), a jump of several releases.
No production host has an MSI install yet: these three can be reproduced before the
release on the project's MSI test VM (a 9.x MSI for the jump).

At the next release: bump `roles/openssh/vars/main/msi.yaml` (release tag, MSI name,
sha256; the two MSIs must share their UpgradeCode), run it on a VM with the previous
MSI (the project repo builds one with `test_vm_openssh_msi`), then one lab PC, then
the lab.
