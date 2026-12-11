# w32time — Windows Time service

Sets where a host takes its time from, resyncs it and reports how far off it is. The
host decides the mode at run time: a domain member follows the domain hierarchy (its
DC), any other host polls NTP servers. Domain controllers are refused.

## Actions

| Action | Does |
|---|---|
| `info` (default) | Read only: mode, configured servers, source, offset measured against it, last sync, clock jumps since boot, last Time-Service warning, and a verdict (below). The result stays in the `win_workman_w32time` fact |
| `on[-<mode>]` | Configure the source for the mode, set the service to automatic (delayed start), then `resync`. A mode argument wins over the variable: `w32time-on-ntp` |
| `resync` | Resync now and wait until the offset is within `max_offset`; fails if it is not after `resync_timeout`. Corrects any offset, however large |
| `off` | Back to what Windows does on a host like this one: `time.windows.com,0x9` on a workgroup host, the domain hierarchy on a member; poll 2^10–2^15 s |

Verdicts of `info`:

| Verdict | Meaning |
|---|---|
| `ok` | synced from the configured source, offset within `max_offset` |
| `offset` | the offset is above `max_offset` |
| `cmos` | the source answers but the host has not synced from it: source "Local CMOS Clock" |
| `stale` | last sync older than twice the longest poll interval |
| `unreachable` | the NTP server does not answer (blocked by `web_lock`, DNS, firewall) |
| `dc_no_ntp` | domain member, and its DC does not answer NTP |
| `policy` | Group Policy sets W32Time: `on` and `off` write nothing |

## Variables

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_w32time_mode` | `auto` | `auto`: domain members follow the domain, other hosts the servers below; `ntp` (on a member only with `override_domain`); `domain` (fails on a host not in a domain) |
| `win_workman_w32time_servers` | `[time.windows.com]` | NTP servers of the `ntp` mode; a comma-separated string works too (a survey answer) |
| `win_workman_w32time_poll_interval` | `3600` | Longest interval between polls in the `ntp` mode, seconds, 64–65536, rounded down to a power of two (3600 → 2048) |
| `win_workman_w32time_override_domain` | `false` | Allow the `ntp` mode on a domain member |
| `win_workman_w32time_max_offset` | `2` | Seconds: above it `info` says `offset` and `resync` fails |
| `win_workman_w32time_resync_timeout` | `60` | Seconds `resync` waits for the offset to come within `max_offset` |

The servers of a lab belong in its `group_vars`, e.g. public servers close to it:

```yaml
win_workman_w32time_servers:
  - ntp1.inrim.it
  - ntp2.inrim.it
```

## Notes

- **Client mode (`0x8`), not the Windows default `0x9`.** With `0x9` W32Time polls every
  `SpecialPollInterval` (16384 s on Windows 11 25H2), and after every start of the
  service the peer stays pending for a whole interval: a host switched on in the
  morning keeps the CMOS time, source "Local CMOS Clock", for hours, while the
  NtpClient logs samples received (event 37) and no sync (event 35). With `0x8` it
  syncs within seconds of the service start (about 2.5 minutes after boot, as the
  start is delayed), then polls between `MinPollInterval` (2^10 s) and
  `MaxPollInterval`, which `poll_interval` sets.
- **Domain members** keep the domain hierarchy (`NT5DS`): they want signed time from a
  DC and Kerberos refuses a skew over 5 minutes. `on` only restores `domhier` when a
  former manual setup replaced it. If the DC gives no time (`dc_no_ntp`), fix the DC
  (on Samba, chrony or ntpd with `ntp_signd`) rather than pointing the members
  elsewhere; `ntp` on a member needs `win_workman_w32time_override_domain`.
- **Offsets are stepped, not slewed.** W32Time steps the clock only past
  `MaxAllowedPhaseOffset` (1 s on a workgroup host, 300 s on a domain member) and
  below `MaxPosPhaseCorrection` / `MaxNegPhaseCorrection` (54000 s, 15 h, on a
  workgroup host; no limit on a member). Within the first it slews, which on a member
  leaves 2-300 s for minutes or hours; past the second it refuses. When the offset is
  above `max_offset`, `resync` sets the first to 1 s and lifts the second to
  `0xFFFFFFFF` for the resync, then puts both back, so a member still takes signed
  time from its DC. Tested with +30 s on a member and two days on both.
- **Domain member defaults**, as joining leaves them: `Type=NT5DS`, poll 2^10–2^15 s,
  `SpecialPollInterval` 3600, phase correction unlimited. The DC is found with
  `nltest /dsgetdc:`: `Domain.GetComputerDomain()` needs a domain account, and the
  connection may be a local one.
- **w32tm output is not parsed for meaning.** It is localised, and `w32tm /resync`
  prints "no time data was available" and exits 0 even when it did sync. The role
  measures the offset with `w32tm /stripchart` (negative: the host is ahead) and reads
  the registry, the line positions of `w32tm /query /status` and the event ids.
- **Clock jumps** are the Kernel-General event 1 entries since boot of a minute or
  more: a resync after a long time off, a change by hand, or, when one shows at every
  start, a failing RTC battery.
- **`web_lock`** blocks outbound traffic outside the lab network: while locked, a
  server outside it is `unreachable`. Use a server inside the lab or add it to
  `win_workman_web_lock_allow`.
- **Group Policy** on W32Time (`HKLM\SOFTWARE\Policies\Microsoft\W32Time`) wins over
  the service keys: the role reports it and leaves it alone.
