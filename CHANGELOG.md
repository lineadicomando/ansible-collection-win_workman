# Changelog

Releases are the `v*` tags, made by `tools/release.sh`; what each contains is
`git log --oneline <previous-tag>..<tag>`. Only what a user must act on is noted here.

## Upgrade notes

- **v0.22.0** — `restart-settle` no longer restarts a host whose only pending
  reboot is `PendingFileRenameOperations`: it reports it, and the workflow's last
  `restart` (or `restart-if-pending`) consumes it. `win_workman_restart_settle_uptime`
  (180 s) now applies only while CBS `RebootPending`, WU `RebootRequired` or
  `WinSxS\pending.xml` is set; without them the host is ready once servicing is idle.
- **v0.21.0** — `w32time` checks a domain member's DC before it uses it. In `auto`,
  a member whose DC is not found (its DNS servers are not the domain's) or refuses its
  computer account is no longer switched to the domain hierarchy: it keeps its time
  source and fails with the new verdicts `dc_not_found` or `secure_channel`, where it
  used to fail with `dc_no_ntp`. `win_workman_w32time_domain_fallback: ntp` gives
  such a host with no working source the NTP servers.
- **v0.18.0** — `restart`, and every role that reboots through it (`wu-run`, `sfc`,
  `wim-repair`, `autologon`, `gcpw`), no longer uses `win_reboot`. Before rebooting it
  waits up to `win_workman_restart_servicing_wait` (1800 s) for an automatic repair,
  DISM or sfc to end, and fails the host without rebooting if they last
  (`win_workman_restart_when_busy: force` reboots anyway). It watches the shutdown from
  the controller and fails a host whose shutdown Windows servicing holds (TiWorker
  without CPU for `win_workman_restart_stuck_minutes`, 5) or that is still up after
  `win_workman_restart_shutdown_timeout` (1800 s), instead of waiting up to twice
  `win_workman_restart_timeout`. An inventory that raised `win_workman_restart_timeout`
  for slow updates keeps it for the wait after the reboot. `shutdown` accepts a shutdown
  already in progress (1115).
- **v0.17.0** — `wim-repair` waits up to `win_workman_wim_repair_servicing_wait`
  (1800 s) for Windows to finish servicing the component store on its own (automatic
  repair, update install, DISM or sfc running) before it restarts or repairs, and fails
  the host with the reasons if it is still busy then, repairing nothing; `0` restores the
  old behaviour. The repair itself now fails after `win_workman_wim_repair_timeout`
  (5400 s), saying what servicing was doing; DISM is not stopped; `0`: no limit.
- **v0.15.0** — package roles force-close the programs listed in the new schema field
  `kill_processes` before an install (not when there is nothing to install) and before
  `off`; unsaved work in them is lost. Newly closed: Veyon Master and Configurator,
  Firefox; Chrome now also before an install, Edge and Firefox also before `off`. Run
  updates of these roles when nobody is using the program.
- **v0.14.0** — `sfc` fails a host whose scan has not finished after
  `win_workman_sfc_timeout` (3600 s), saying what component servicing was doing; `0`
  restores the old unbounded wait. A host that needs a restart to complete a repair is
  now restarted also when sfc failed on other files.
  `wu-run` waits for Windows to finish servicing of its own before its first restart, and
  tries a failed round again (up to `win_workman_wu_retries`, 3) when Windows was
  installing the same updates or a download timed out, instead of failing the host;
  `win_workman_wu_retries: 0` restores the old behaviour.
- **v0.13.0** — `wim-scan` and `wim-check` fail a host whose DISM call has not finished
  after `win_workman_wim_timeout` (2700 s), saying what component servicing was doing;
  `0` restores the old unbounded wait. `wim-repair` restarts the host first when Windows
  has a reboot pending, as `sfc` does; `win_workman_restart: false` avoids it.
- **v0.11.1** — over SSH, set `ServerAliveInterval` in `ansible_ssh_common_args` (e.g.
  `-o ServerAliveInterval=15 -o ServerAliveCountMax=4`): without it a reboot could leave
  `restart`, `wu-run` or `sfc` waiting forever on a connection the host had dropped.
  `restart` now gives up on such a hang after twice `win_workman_restart_timeout` plus
  two minutes and checks the host again on a new connection.
- **v0.10.1** — an `openssh-harden` or `openssh-unharden` that failed with
  "'ansible_user' is undefined" (`--user` with an inventory that does not define it) had
  already taken the managed directives out of the `Match` blocks: run it again on those
  hosts. `AllowUsers` now names the account of `--user`.
- **v0.9.4** — `galene` no longer writes its access tokens to the run logs. Those already
  logged stay valid: change them once (`docs/roles/catalog/galene.md`, *Access tokens*).
  `sfc` may restart the host after the scan too, and `wu-run` fails a host when an update
  reported as installed was not applied; `win_workman_restart: false` avoids the first.
- **v0.7.0** — `secure_ssh` became a deprecated alias of `openssh-harden` /
  `openssh-unharden`. Hosts hardened by `secure_ssh` before it need one
  `openssh-harden`: the old role never restarted sshd (so `PasswordAuthentication no`
  waited for the next reboot) and put `AllowUsers` inside `Match Group administrators`.
