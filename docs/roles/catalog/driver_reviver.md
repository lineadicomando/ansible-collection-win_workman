# driver_reviver — Driver Reviver

Driver Reviver, commercial driver updater by ReviverSoft (Corel), NSIS installer
(`registry` provider, uninstall through the helper with `/S`). It runs as a trial: it
scans and lists outdated drivers, but applying them needs a registration code entered
in the GUI. The role deploys it, it does not activate it.

## Notes

- Install switches: besides the NSIS `/S`, the vendor's `/NO_UI` and
  `/DISABLEPOSTPAGES`; without them the setup opens its post-install pages and
  launches the application.
- The 32-bit setup switches to the 64-bit registry view: the product lands in
  `C:\Program Files\ReviverSoft\Driver Reviver`, its key in the 64-bit Uninstall
  hive, not under `Program Files (x86)` / `WOW6432Node`.
- The vendor link redirects to the current build; the schema pins the resolved URL so
  the checksum stays valid when a new release is published.
- What the install leaves (Windows 11 x64):

  | Item | Value |
  |---|---|
  | Install tree | `C:\Program Files\ReviverSoft\Driver Reviver` (~40 MB) |
  | Uninstall entry | `Driver Reviver`, publisher `Corel Corporation` |
  | Shortcuts | `%Public%\Desktop\Driver Reviver.lnk`, Start Menu `ReviverSoft\Driver Reviver` |
  | Scheduled tasks | `Start Driver Reviver Schedule`, `… Update`, `… Check Driver Update`, `… First Schedule`, `… for User(logon)` |
  | Companion | `C:\Program Files\ReviverSoft\Smart Monitor` (~26 MB) |
  | Service | `ReviverSoft Smart Monitor Service`, Automatic, running |

  The installer creates the shortcuts and scheduled tasks and `Uninstall.exe` removes
  them, so the schema declares none.
- The bundled Smart Monitor (notification component shared by the Reviver products,
  auto-start service plus tray application) registers **no Uninstall entry**: invisible
  to `detect_sw` and to *Apps & features*, and `off` leaves it in place (another
  Reviver product may need it). To remove it once no other Reviver product is
  installed:

  ```powershell
  Stop-Service 'ReviverSoft Smart Monitor Service'
  & 'C:\Program Files\ReviverSoft\Smart Monitor\Uninstall.exe' /S _?='C:\Program Files\ReviverSoft\Smart Monitor'
  ```
