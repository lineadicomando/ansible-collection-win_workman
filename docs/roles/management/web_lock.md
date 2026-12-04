# web_lock — Block the network outside the lab

Blocks every outbound connection of a host except to the lab network and the allowed
addresses: the web, and any other way out, Tor Browser portable included. One
Block rule in Windows Firewall; nothing is installed. For student PCs, never for the
teacher's.

## Actions

| Action | Does |
|---|---|
| `on` (default) | Save the profiles' `Enabled` setting (once); allow SSH and the ports of `win_workman_web_lock_inbound` in; enable the firewall on every profile; create or update the outbound Block rule; fail if group policy keeps it from applying |
| `off` | Remove the role's rules and give the profiles back their saved setting; on a host not locked changes nothing |
| `status` | Report whether the lock is in force, the profiles and the blocked ranges; changes nothing |

## Variables

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_web_lock_allow` | `[]` | Reachable besides the lab network: address, `a.b.c.d/n` or `a-b`, IPv4 or IPv6; no names |
| `win_workman_web_lock_deny` | `[]` | Blocked even inside the allowed addresses: an HTTP proxy, a router that relays |
| `win_workman_web_lock_auto_subnet` | `true` | Allow the network of the address Ansible reaches the host at |
| `win_workman_web_lock_wifi_pin` | `true` | On Wi-Fi, keep the host on the network it is on while locked (below) |
| `win_workman_web_lock_inbound` | `[{name: veyon, port: 11100}]` | Inbound ports kept open while locked, besides SSH (below) |

Each entry of `win_workman_web_lock_inbound` becomes the rule
`win_workman-web_lock-in-<name>`; one taken out of the list loses its rule at the next
`on`:

| Key | Default | Meaning |
|---|---|---|
| `name` | — | `a-z`, `0-9`, `_`; not `ssh` |
| `port` | — | A port or a range (`3389`, `5900-5910`) |
| `protocol` | `TCP` | `TCP` or `UDP` |
| `from` | `lab` | `lab` (the lab network and `win_workman_web_lock_allow`), `any`, or a list of addresses, networks or ranges |

```yaml
win_workman_web_lock_inbound:
  - { name: veyon, port: 11100 }
  - { name: rdp, port: 3389 }
```

## How it holds

- **Addresses, not programs.** The rule blocks the complement of the allowed
  addresses for every program and protocol. Tor's bridges are built to get past
  blocklists (obfs4 and webtunnel on port 443, snowflake over WebRTC to changing
  peers, meek through a CDN): with every address outside the lab cut off, none has
  anywhere to connect to. Port or domain blocklists, browser policies and a fake
  proxy all leave one of them open.
- **Block, not a default outbound action.** A Block rule wins over every Allow rule,
  so the outbound rules installers add do not open a way out.
- **The lab network by its prefix**, read from the address the SSH session came in on
  (`SSH_CONNECTION`; without it, `ansible_host` if it is an address of the host).
  Windows' `LocalSubnet` would also cover a phone tethered over USB or a Wi-Fi stick.
  Also always allowed: loopback, link-local, multicast, broadcast (the local
  segment, nothing routed).
- **Firewall on in every profile** while locked, or a profile with it off would not
  apply the rule. `on` checks what the host enforces (`ActiveStore`), after group
  policy: a GPO that turns a profile off or ignores local rules makes it fail.
- **SSH and the listed ports stay in.** Turning a profile on could cut inbound
  connections whose rules do not cover that profile, and with SSH the way back
  (`web_lock-off`). So, before any profile is turned on, the role allows inbound TCP
  to the port of sshd (from `SSH_CONNECTION`, else 22) from anywhere, and the ports
  of `win_workman_web_lock_inbound`. SSH is not limited to the controller's address:
  the controller may be a laptop that moves. The controller need not be allowed out
  either: replies to an accepted connection are not new outbound connections, so
  Ansible reaches a locked host from any address (the regression test denies the
  controller and connects again).
- **Wi-Fi stays on the lab network.** Once the Internet is cut, Windows'
  connectivity test (NCSI) fails, the network is marked *No Internet* and WLAN
  AutoConfig moves to another known network that seems better: another address,
  out of Ansible's reach. Seen on a lab of notebooks with a second known network.
  When the interface the SSH session came in on is Wi-Fi, `on` adds two WLAN
  filters, which only an administrator can change: allow its SSID, then deny all the
  others (in that order, or the current network would go). This comes first, before
  any other change: if it fails, the filters are taken back and nothing is locked.
  If the interface loses the network within 15 s of the filters (a wrong SSID), the
  same. The SSID is saved (`WifiSsid`) before the filters, and `off` removes both.
  Allowing the NCSI probe instead would mean allowing CDN addresses, a way out for
  Tor. The filters also keep the host off a phone's hotspot.
- **The SSID from the event log.** `netsh wlan show interfaces` and the WLAN API
  give no SSID on Windows 11 with location services off, even to an administrator
  ("Network shell commands need location permission"). The role takes it from the
  last event 8001 (connected) of the interface's GUID in
  `Microsoft-Windows-WLAN-AutoConfig/Operational`. The network profile's name
  (`Get-NetConnectionProfile`) is usually the SSID but not always (`Network 2`).

## Notes

- **It blocks everything, not only the web.** A DC, DNS server, file share, licence
  server or Veyon master on another network must be in `win_workman_web_lock_allow`.
  `on` warns when the DNS servers of the lab interface end up blocked: name
  resolution, and a domain logon, would stop. Windows Update, Defender signatures
  and time sync from the Internet stop while locked.
- **Not a defence against administrators.** A student who is a local administrator can
  remove the rule. Booting from a USB stick bypasses any setting of the host: that is
  closed in the firmware (password, boot order).
- **A proxy in the lab network is a way out**: put it in `win_workman_web_lock_deny`.
  DNS tunnelling through the DC's forwarder is still possible in theory; Tor does not
  do it.
- Veyon's port is the default 11100: with another `VeyonServerPort`, change the entry.
  Veyon's demo mode needs more than the inbound port: the clients connect out to the
  demo server on the teacher's PC (port 11400), so the teacher's PC must be in the
  lab network or in `win_workman_web_lock_allow`. The same for Galene.
- `on` again recomputes the rule (after changing the lists) and keeps the setting
  saved the first time, under `HKLM:\SOFTWARE\Ansible\WebLock`. A run cut before
  `Saved=1` saves again next time. Without a saved state, `off` still removes the
  rule (it is the role's, by name) and leaves the profiles as they are.
- Rules: `win_workman-web_lock-out`, `win_workman-web_lock-in-ssh`,
  `win_workman-web_lock-in-<name>`, group `win_workman web_lock`, visible in
  *Windows Defender Firewall with Advanced Security*. `off` removes the whole group.
- The Wi-Fi filters are system-wide: a site that had its own `denyall` filter
  loses it at `off`. With `win_workman_web_lock_wifi_pin: false`, `on` removes the
  filters a previous `on` added. A host left unreachable on another network is
  restored at the console with a script running what `off` does.
- Lists of allowed or blocked sites (whitelist/blacklist) are not done yet: see
  `TODO.md`.
- Tried on a lab of Windows 11 26H2 notebooks on Wi-Fi (Italian, location services
  off, a second known network in range), 2026-12-04: with the pin the host stayed on
  the lab network, showed no other network and kept Veyon; `off` removed rules and
  filters and the other networks came back. `off` also clears a lock made before
  the pin existed. Event 8001's field names are not localised, and `netsh wlan add
  filter` works without location services.
- Regression test: `tests/web_lock.yaml` in the project repository.
