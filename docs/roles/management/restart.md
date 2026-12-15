# restart — Controlled reboot

Reboots the host through `pkg_utils` `restart` and waits until it is really back.

## Actions

| Action | Does |
|---|---|
| `on` *(default)* | reboot unconditionally |
| `if-pending` | reboot only when a reboot is pending: CBS `RebootPending`, WU `RebootRequired`, `PendingFileRenameOperations` or `WinSxS\pending.xml`; a bare `if` or another condition fails |
| `settle` | for a host just switched on: wait until it is ready, riding out the reboots Windows makes on its own, then reboot while CBS `RebootPending`, WU `RebootRequired` or `WinSxS\pending.xml` is set (at most `win_workman_restart_settle_rounds` times); `PendingFileRenameOperations` alone is only reported |

## Variables

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_restart_timeout` | `600` | seconds to wait for the host after the reboot, until it is ready |
| `win_workman_restart_servicing_wait` | `1800` | seconds to wait, before rebooting, for servicing a shutdown would wait on; still busy then, the host fails and does not reboot |
| `win_workman_restart_when_busy` | `fail` | `force`: reboot without that wait |
| `win_workman_restart_shutdown_timeout` | `1800` | seconds the host may take to go down once the reboot is sent |
| `win_workman_restart_stuck_minutes` | `5` | minutes TiWorker may use no CPU while it holds the shutdown before the host fails |
| `win_workman_restart_settle_timeout` | `1800` | `settle`: seconds the host has to be ready; not ready then, it fails saying what servicing was doing |
| `win_workman_restart_settle_uptime` | `180` | `settle`: seconds the host must have been up to count as ready while a reboot flag (CBS, WU, `pending.xml`) is set, also after the restarts it makes; without one, no minimum |
| `win_workman_restart_settle_pending` | `restart` | `settle`, with a reboot pending: `restart`, or `fail` the host without restarting it |
| `win_workman_restart_settle_rounds` | `3` | `settle`: most restarts; a reboot still pending then fails the host |

## Notes

- **Before the reboot.** A shutdown waits for Windows servicing to finish: an automatic
  repair of the component store stuck downloading from Windows Update held one for 14
  minutes, until TiWorker was ended by hand. When an automatic repair, DISM or sfc is
  at work, the reboot waits up to `win_workman_restart_servicing_wait`, then the host
  fails without rebooting: `Restart not sent: Windows is still servicing the component
  store after 1800 s, and a shutdown would wait on it: …`. A plain servicing session
  (TiWorker, after updates) is only reported: the shutdown completes it.
- **The shutdown** is watched from the controller: the port closing, or a newer boot
  time, means the host went down. No SSH command stays open on a host going down. While
  the port stays open, TiWorker's CPU time tells a shutdown that installs updates (it
  moves) from one held by stuck servicing: TrustedInstaller in PRESHUTDOWN and TiWorker
  without CPU for `win_workman_restart_stuck_minutes` fail the host with what was read
  (`… held by Windows servicing: TrustedInstaller in PRESHUTDOWN since …, waiting on
  TiWorker …, which has used no CPU for 5 min. The host has not restarted. Ending
  TiWorker lets the shutdown go on; shutdown /f is refused meanwhile (1115).`). Nothing
  is forced. CBS.log being written is no sign of progress: a stuck download logs the
  same line every 2 seconds. A shutdown already in progress (1115) is watched the same
  way; a scheduled one (1190) is aborted and the reboot sent again.
- **After the reboot**, the host counts as back when its boot time is newer than before,
  `sshd` runs, it has been up for 60 s and component servicing is idle: TrustedInstaller
  and TiWorker stopped through 20 s, or, since TrustedInstaller can stay running long
  after its work, TiWorker using under a second of CPU in 20 s and `CBS.log` not
  written for 2 minutes: after updates Windows finishes installing at boot
  and may reboot again on its own once the logon screen is up, and the next task would
  run into that reboot. A connection lost meanwhile only makes it wait again, until
  `win_workman_restart_timeout`; past it the host fails saying what servicing was doing.
- **`settle`, after Wake-on-LAN.** Windows completes at boot the updates it prepared
  before the shutdown, and some cumulative updates take a second reboot that
  TrustedInstaller makes on its own (event 1074, "Operating System: Upgrade (Planned)")
  2–4 minutes after boot, when sshd already answers and the first maintenance task has
  started: the host drops out of the run as unreachable. A Fast Startup shutdown
  completes nothing, so a reboot pending then is still pending at the next boot.
  `settle` waits until the host is ready as after a `restart` (sshd up, component
  servicing idle and, while a reboot flag is set, up
  `win_workman_restart_settle_uptime`), a reboot meanwhile only making it wait
  again, then checks the reboot flags of `if-pending` and restarts while one is set.
  Windows reboots on its own only with CBS `RebootPending`, WU `RebootRequired` or
  `pending.xml` set: without them the host is ready as soon as servicing is idle, and
  `PendingFileRenameOperations` alone (EdgeUpdate queues one at almost every start) is
  reported and left to the workflow's last restart. Windows Update downloading and installing
  on its own (paused updates expired) keeps TrustedInstaller busy: the wait can take
  minutes, and the host fails after `win_workman_restart_settle_timeout`.
- Set `ansible_ssh_common_args: "-o ServerAliveInterval=15 -o ServerAliveCountMax=4"`
  (next to any other `-o`) in the inventory: a command on a connection that a host drops
  without FIN or RST waits forever unless the client probes it.
- `win_workman_restart: false` does not stop this role; it only stops the roles that
  reboot on their own (`wu`, `sfc`).
- Before rebooting, `if-pending` prints the flags set and, for
  PendingFileRenameOperations, up to 20 of the queued operations; the reboot consumes
  them, so the run log is the only place left to read them. Every role using `pkg_utils`
  `pending_restart` (`wu-run`, `sfc`, the AutoCAD roles) prints the same:

  ```
  Reboot pending: PendingFileRenameOperations
  rename C:\Windows\Temp\app\new.dll -> C:\Windows\Temp\app\app.dll
  delete C:\Windows\Temp\app\old.dll
  ```
