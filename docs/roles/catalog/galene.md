# galene — Galène teacher screen broadcast

Broadcasts the teacher's screen and system audio to the students' PCs with
[Galène](https://galene.org/), a WebRTC videoconference server (MIT). The **master**
(the teacher PC) runs Galène as a Windows service; the **clients** (the students' PCs)
only get a desktop shortcut that opens the master's room in an Edge app window. Not a
`pkg_utils` package: the role has its own actions only (no `download`, `copy`,
`is_present`, `usr`).

## Actions

| Action | Does |
|---|---|
| `on` *(default)* | Master: build if needed, install the service, open the firewall, write group and tokens, add the teacher shortcut. Client: add the shortcut to the master |
| `off` | Remove service, firewall rules, `win_workman_galene_install_dir` and both shortcuts; the same on master and client |
| `info` | Check without changing anything (below) |
| `build` | Only download the source and WinSW and build `galene.exe` on the controller |

A host is the master with the `master` argument (`galene-on-master`,
`galene-info-master`) or `win_workman_galene_master: true`; any other host is a client.

## Variables

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_galene_master` | `false` | This host is the master (same as the `master` argument) |
| `win_workman_galene_master_host` | the teacher of the host's lab (below) | Inventory host the client shortcuts point to (its `ansible_host`, else its name) |
| `win_workman_galene_clients_group` | `students` | Group of the clients: those whose master is this host get a token on it |
| `win_workman_galene_group` | `lab` | Galène group (room) |
| `win_workman_galene_group_display_name` | `Ascolto docente` | Room title shown in the client |
| `win_workman_galene_max_clients` | `60` | Maximum clients in the room |
| `win_workman_galene_master_username` | `Docente` | Name the master joins with |
| `win_workman_galene_http_port` | `8443` | TCP port of the web server |
| `win_workman_galene_udp_port` | `8444` | One UDP port for all the media (ICE UDP mux) |
| `win_workman_galene_install_dir` | `C:\Program Files\Galene` | Install directory on the master |
| `win_workman_galene_service_name` | `Galene` | Service name |
| `win_workman_galene_firewall_remoteip` | `LocalSubnet` | Remote addresses allowed: `LocalSubnet`, `Any` or a list |
| `win_workman_galene_firewall_profiles` | `[domain, private, public]` | Firewall profiles of the rules |
| `win_workman_galene_secret_file` | `{{ win_workman_storage_path }}/galene/<inventory>_secret` | Controller file of the token secret |
| `win_workman_galene_token_expires` | `2099-12-31T23:59:59Z` | Token expiry |
| `win_workman_galene_browser` | `C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe` | Browser the shortcuts open (Chromium flags `--app`, `--new-window`) |
| `win_workman_galene_master_shortcut` | `Ascolto docente - Trasmetti` | Name of the master's shortcut on the Public Desktop, without `.lnk` |
| `win_workman_galene_master_shortcut_description` | `Trasmetti schermo e audio agli studenti` | Comment of the master's shortcut |
| `win_workman_galene_client_shortcut` | `Ascolto docente` | Name of the clients' shortcut on the Public Desktop, without `.lnk` |
| `win_workman_galene_client_shortcut_description` | `Guarda e ascolta lo schermo del docente` | Comment of the clients' shortcut |

## Notes

### Master and client

| | Master | Client |
|---|---|---|
| Files | `galene.exe`, `static\`, `groups\<group>.json`, `data\var\tokens.jsonl`, `VERSION`, WinSW wrapper and its XML, `logs\` | none |
| Service | `Galene`, automatic, LocalSystem, restarted by WinSW 10 s after a crash | — |
| Firewall | `Galene HTTP (win_workman)` TCP and `Galene media (win_workman)` UDP | — |
| Shortcut | Edge `--new-window http://localhost:<port>/group/<group>/?token=…` | Edge `--app=http://<master>:<port>/group/<group>/?token=…` |

The master must be the teacher PC. The teacher opens `http://localhost`, which
browsers treat as a secure context, so screen and audio sharing work over plain HTTP
(`-insecure`) without a certificate. In the sharing dialog choose the whole screen and
*Share system audio*. The clients only receive, which needs no secure context. A
master on another PC would need HTTPS with a certificate the teacher's browser trusts,
and the role does not manage that. `-turn ""` disables the built-in TURN server.

The default master of a host is the one host of `teachers` that shares a group holding a
single teacher with it (its lab group), else the only host of `teachers`; with several
labs it is never another lab's teacher. When that finds none or more than one, set
`win_workman_galene_master_host` in the group_vars of the lab (in the inventory, not as a
play variable: the master reads it from its clients' hostvars). A client fails when the
master is empty or names the client itself, and when it is not in
`win_workman_galene_clients_group` (the master would have no token for it).

### Access tokens

Nobody types a user name or password: each shortcut carries a token, the first 32 hex
digits of SHA-256 of the secret plus `-master` or the host name. The secret is kept on
the controller (one per inventory, 40 characters, created on first use, `run_once` so
parallel hosts cannot create two), so tokens are the same on every run:

- the master's token has `op`, `present` and `message` and joins as
  `win_workman_galene_master_username`;
- each host of `win_workman_galene_clients_group` whose master it is gets its own token with no
  permissions, so it can only watch and listen, and joins with its host name, which
  the teacher sees in the user list.

The token file on the master lists the clients known to the inventory: **after adding a
client, run `galene-on-master` again**. `info` reports a token count that does not
match the inventory. Galène reloads the token and group files without restarting.

The tokens are kept out of the run logs (`info` shows `token=***`), but they are in the
shortcuts on the Public Desktop, readable by any user of the PC. They do not expire
before `win_workman_galene_token_expires`. **To change them**, delete
`win_workman_galene_secret_file` on the controller, then run `galene-on-master` and
`galene-on` on the clients. Do it once where runs of a version up to 0.9.3 wrote them
to the logs.

On the client the *Connect* button is still there: that click is the user gesture that
lets the browser play the audio.

### Build

Upstream publishes the source only. `galene.exe` is cross-compiled on the controller
(`tasks/build.yaml`), once per version, into
`{{ win_workman_storage_path }}/galene/<version>/` with the web client (`static/`) and
the licence. The controller needs Go, any version from 1.21 (`dnf install golang`,
`apt install golang-go`): Go downloads the pinned toolchain itself (`GOTOOLCHAIN`).
`GOPROXY` and `GOSUMDB` are set explicitly because some distributions default to
`GOPROXY=direct`, with which neither the toolchain nor the modules resolve. With the
toolchain pinned the build is reproducible, so the sha256 of `galene.exe` is pinned
like an installer's and the build fails if the result differs.

Galène does not implement the Service Control Manager protocol, so it runs under
[WinSW](https://github.com/winsw/winsw) (MIT), copied next to it as
`galene-service.exe` with its configuration in `galene-service.xml`. WinSW writes
Galène's output to `logs\`.

Upgrade: bump `win_workman_galene_version`, the source checksum and
`win_workman_galene_exe_checksum` together in `vars/main.yaml`; the build prints the
new checksum when it differs from the pinned one. On the master `on` stops the service
only when `galene.exe` has to be replaced (a running one is locked), and restarts it
when the binary or the service configuration changed.

### `info`

On the master, one result with an `issues` list (empty when all is well):

- service installed, `Running`, start mode `Auto`;
- `galene.exe` running, listening on the TCP port and bound to the UDP port;
- `http://localhost:<port>/` answering 200;
- both firewall rules present, enabled, allowing, with their ports, profiles and
  remote addresses;
- no enabled inbound **block** rule on `galene.exe` (the firewall prompt leaves one
  when a standard user dismisses it, and a block rule wins over any allow rule; `on`
  removes them and the "Query User" rules, as `nodejs26` does for `node.exe`);
- installed version (`VERSION`) against the role's version;
- number of tokens against the clients in the inventory;
- link speed against the bandwidth the clients need.

On a client: the shortcut exists and points to the expected URL (a shortcut that
differs only in the token is reported as `token differs`), and the master answers on
its TCP port within 3 s.

### Bandwidth

Galène is a selective forwarding unit: it sends one copy of the stream to each client.
At about 2.5 Mbit/s per client, 30 students need about 75 Mbit/s from the teacher PC,
at the limit of a 100 Mbit/s port. `info` warns when the estimate exceeds 80% of the
fastest active link.
