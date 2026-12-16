# winfsp — WinFsp

WinFsp (Windows File System Proxy), MSI, set up for virtiofs shares on KVM/QEMU
guests: `on` installs [`virtiogt`](virtiogt.md) first (`winfsp-on-nodep` skips it) and sets `VirtioFsSvc` (a
service of the guest tools) to automatic and started.

## Notes

- For virtual machines only: on a physical PC it also installs the VirtIO guest tools,
  and `VirtioFsSvc` has no virtiofs device to serve.
- `VirtioFsSvc` is declared under `services`, so it is stopped before an install and
  before `off`; `off` leaves it stopped, still automatic, and the guest tools
  installed.
- WinFsp names its entry after the release year: `searchName` is `WinFsp 20*`.
