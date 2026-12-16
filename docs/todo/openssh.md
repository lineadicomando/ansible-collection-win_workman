# OpenSSH Server (`openssh`)

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md). The role and
the reasoning behind `update` are in `docs/roles/management/openssh.md`.

## `openssh-update`: first run on a production host

**Priority:** P2 — tested on a VM only; it touches the one service every run depends on  
**Status:** waiting on upstream: `10.4.0.0p1-Preview` (2026-10-20) is still the latest
release and the pinned one (pin checked 2026-12-16 at v0.30.0)

Tested 2026-11-15 (`22ec497`) on a Windows 11 VM, MSI 10.0.0.0 → 10.4.0.0: upgrade
through the dispatcher, second run a no-op, `sshd_config`,
`administrators_authorized_keys` and `DefaultShell` kept, a capability host refused,
sshd down ~3 s with the play's session surviving. Not tested: an `msiexec` failure
(rollback, then sshd started again), an sshd that does not come back (fails after
`win_workman_openssh_update_up_timeout`; console needed), a jump of several releases.

At the next release: bump `roles/openssh/vars/main/msi.yaml` (release tag, MSI name,
sha256; the two MSIs must share their UpgradeCode), run it on a VM with the previous
MSI (the project repo builds one with `test_vm_openssh_msi`), then one lab PC, then
the lab.

## Remove the `secure_ssh` alias

**Priority:** P3 — at a `minor` release (a removal changes behaviour); overdue  
**Status:** still in place at v0.30.0 (checked 2026-12-16); deprecated in v0.7.0, every
minor since v0.10.0 went out without the removal

Remove together: `roles/secure_ssh/` (deprecation notice, runs `openssh-harden` or
`-unharden`, `meta/mcp.yaml`), the `win_workman_secure_ssh_*` fallbacks in
`roles/openssh/defaults/main.yaml` and their description in
`roles/openssh/meta/mcp.yaml`, the *secure_ssh* section of
`docs/roles/management/openssh.md` and its mention in `docs/index.md`; then
`tools/fleet_skills.py`. Repeat the upgrade note from `CHANGELOG.md` in the release
commit.
