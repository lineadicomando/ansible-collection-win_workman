# w32time — Windows Time service

Sets where a host takes its time from, resyncs it and reports how far off it is. The
host decides the mode at run time: a domain member follows the domain hierarchy (its
DC), any other host polls NTP servers. Domain controllers are refused.

## Actions

| Action | Does |
|---|---|
| `info` (default) | Read only: mode, configured servers, source, offset measured against it, last sync, clock jumps since boot, last Time-Service warning, and a verdict (below). On a domain member also the DC found (`dc`: name, address, `TIMESERV` flag, secure channel) and the DNS servers of the host (`dns`). The result stays in the `win_workman_w32time` fact |
| `on[-<mode>]` | Configure the source for the mode, set the service to automatic (delayed start), then `resync`. A mode argument wins over the variable: `w32time-on-ntp`. In `auto`, a member that cannot use its DC fails and is not switched to it (below). The result has the configuration before (`config_before`) and after (`config`) |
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
| `dc_not_found` | domain member, and no DC is found for its domain: its DNS servers (`dns`) are not the domain's |
| `secure_channel` | domain member, the DC is found but refuses its computer account (`nltest /sc_query` not 0): repair the secure channel or join the domain again |
| `dc_no_ntp` | domain member, the DC is found and accepts it, but gives no time: no NTP answer, or no `TIMESERV` flag |
| `policy` | Group Policy sets W32Time: `on` and `off` write nothing |

## Variables

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_w32time_mode` | `auto` | `auto`: domain members follow the domain, other hosts the servers below; `ntp` (on a member only with `override_domain`); `domain` (fails on a host not in a domain) |
| `win_workman_w32time_servers` | `[time.windows.com]` | NTP servers of the `ntp` mode; a comma-separated string works too (a survey answer) |
| `win_workman_w32time_poll_interval` | `3600` | Longest interval between polls in the `ntp` mode, seconds, 64–65536, rounded down to a power of two (3600 → 2048) |
| `win_workman_w32time_override_domain` | `false` | Allow the `ntp` mode on a domain member |
| `win_workman_w32time_domain_fallback` | `none` | `auto` on a member that cannot use its DC and has no working source: `none` leaves the configuration as it is, `ntp` sets the servers above until the DC can be used. The host fails either way |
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
- **A member is checked before it is pointed at its DC.** `on`, `resync` and `info`
  look for the DC with `nltest /dsgetdc:<domain> /force` and read the secure channel
  with `nltest /sc_query`. A DC that is not found (a static DNS server that does not
  know the domain, e.g. the gateway) or a secure channel the DC refuses (5
  `ERROR_ACCESS_DENIED`: the computer account password no longer matches) leaves the
  domain hierarchy without a source: W32Time logs event 129 and stays on "Local CMOS
  Clock". Then `auto` writes nothing: a host with a working NTP source keeps it, one
  without stays as it is or, with `domain_fallback: ntp`, gets the servers. The host
  fails with `dc_not_found` or `secure_channel`, never with `dc_no_ntp`. `domain`
  given explicitly still writes the domain hierarchy. Netlogon keeps a failed secure
  channel (1311 `ERROR_NO_LOGON_SERVERS`) after the DNS is fixed: `on` and `resync`
  reset it once (`nltest /sc_reset`), `info` only reads it. Event 129 alone tells
  nothing: it is also logged at most starts, before the network is up.
- **A failed switch is undone.** When `on` in `auto` moves a host from a working NTP
  source to the domain hierarchy and the DC then gives no time, the NTP
  configuration is put back and the host fails with `dc_no_ntp`.
- **Offsets past a minute are reported** (`offset_warning`, also in the error of a
  failed host): `warning` from 60 s, `critical` from 240 s, as Kerberos refuses 300 s.
  Without a source a member is measured against the DC's address.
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
  `nltest`: `Domain.GetComputerDomain()` needs a domain account, and the connection
  may be a local one. Not `/dsgetdc /timeserv`: a DC that does not offer time would
  look missing; its `TIMESERV` flag is reported instead.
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
