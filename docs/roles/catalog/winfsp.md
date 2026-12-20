# winfsp — WinFsp

WinFsp (Windows File System Proxy), MSI. On a VirtIO guest (KVM/QEMU, Proxmox) it is
set up for virtiofs shares: `on` installs [`virtiogt`](virtiogt.md) first
(`winfsp-on-nodep` skips it) and sets `VirtioFsSvc` (a service of the guest tools) to
automatic and started. Elsewhere `on` installs WinFsp alone, for the programs that
mount through it (rclone, SSHFS-Win).

| Variable | Default | Effect |
|---|---|---|
| `win_workman_winfsp_virtio_guest` | detected | `true` or `false` overrides the detection: a PCI device of vendor `1AF4` (VirtIO) on the host |

## Notes

- The detection runs at every action; tested 2026-12-20 on a QEMU test VM, and with
  the variable `false` for a physical PC (no guest tools, no service).
- On a VirtIO guest `VirtioFsSvc` is declared under `services`, so it is stopped before an install and
  before `off`; `off` leaves it stopped, still automatic, and the guest tools
  installed.
- WinFsp names its entry after the release year: `searchName` is `WinFsp 20*`.
