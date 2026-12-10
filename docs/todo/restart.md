# `restart`: a reboot held by servicing hangs the run

Backlog entry of the collection, indexed in [`TODO.md`](../../TODO.md).

**Priority:** P1 — seen twice in production; a hung restart also holds the serial queue
of its inventory on cockpit-fleet  
**Status:** proposed 2026-12-09 at `77dd6ae` (v0.13.0), from two cases reported by the
Fleet operator; code of the collection, of `ansible.windows` 3.6.1 and of ansible-core
2.20.4 read, nothing reproduced on a VM yet. Updated 2026-12-10 at `9ba60c7` (v0.16.0)
with a second report (see the end); the Fleet run log of case 2 is still missing

## The two cases

1. **v0.11.0** (before `692de27`), a Windows 11 VM: `pkg_utils : Restart` entered,
   Windows serviced queued updates for 8 minutes before going down (event 1074 by
   TrustedInstaller, "Operating System: Upgrade (Planned)"), came back in seconds, and
   the run stayed on the task until cancelled after 84 minutes. No session of the run on
   the host after the reboot. No `ServerAliveInterval` in the SSH args.
2. **v0.12.3** (with the task timeout and the rescue of `692de27`), a laptop on Wi-Fi,
   with `ServerAliveInterval=15 ServerAliveCountMax=4`: an automatic component repair
   was stuck downloading from Windows Update (TiWorker at 25 %, no CPU). The restart
   was accepted (1074 by `shutdown.exe` at +0:00), TrustedInstaller entered
   `SHUTDOWN_REASON_NOTIFICATION:PRESHUTDOWN` at +0:34 and waited on TiWorker; the host
   stayed up and answered ad-hoc commands with the old boot time for 14 minutes;
   `shutdown /r /f` was refused with **1115** (`ERROR_SHUTDOWN_IN_PROGRESS`). Killing
   TiWorker by hand let the shutdown go on (+14 min); the run still showed no output at
   +31 min and was cancelled.

## What the code says

- **`reboot_timeout` does not bound a single command.** `ansible.windows`
  `plugin_utils/_reboot.py`: `_perform_reboot` runs the reboot command with
  `connection.exec_command`, then `_do_until_success_or_timeout` checks the deadline only
  *between* attempts of the boot-time check and of the test command. The ssh connection
  plugin has no command timeout (`_bare_run` applies its select timeout only while
  waiting for a prompt). A command that never returns waits forever.
- **The keepalive covers a dead peer, not a live host whose command hangs.** In case 2
  the host was up the whole time: SSH probes were answered, so `ServerAliveInterval`
  could not help. During PRESHUTDOWN a new PowerShell (or the one running
  `shutdown.exe`) can stay blocked; which call hung is not known (verbosity 1). The
  keepalive remains right for case 1 (host gone without FIN/RST); it is already in the
  `school` inventory, `docs/installation.md` and the skill `win-edulab-inventory` of the
  project repo.
- **Fleet's SSH args** (`backend/cockpit_fleet/runner.py`): `ANSIBLE_SSH_ARGS` =
  `ControlMaster=auto ControlPersist=60s` + host-key options; `ansible_ssh_common_args`
  is appended, so the master gets the keepalive too. Not the cause.
- **The task timeout should have fired in case 2.** `restart.yaml` sets
  `timeout: 2 * win_workman_restart_timeout + 120` (1320 s by default) on `win_reboot`.
  In ansible-core 2.20 it is a SIGALRM around `handler.run()`, raising `TaskTimeoutError`
  (a `BaseException`, so the `except Exception` of `_reboot.py` and of the ssh retry
  wrapper do not swallow it), and `win_reboot` makes no remote tmp, so `cleanup()` sends
  nothing. Yet at +31 min the run showed nothing past the task start. Not explained;
  candidates: `win_workman_restart_timeout` raised in that inventory (task timeout
  = 2× it), an older ansible-core on the controller, the rescue loop still running (up to
  20 attempts of the test) with its output not shown by Fleet. **First step: get from the
  Fleet operator the stdout/`events.jsonl` of the case-2 run, the value of
  `win_workman_restart_timeout` for that inventory, and `ansible --version` on the
  controller.**
- **Nothing tells "shutdown held by servicing" apart.** The role waits the same way for
  a shutdown that installs updates (minutes, normal: case 1, and every `wu-run` round)
  and for one that will never end (case 2). `pkg_utils/tasks/servicing_state.yaml`
  (v0.13.0) already reads what is needed: busy servicing session (TiWorker > 2 min and
  CBS.log written in the last 5), DISM/sfc, open automatic repair, pending reboot.
- **1115** is not handled anywhere: `win_reboot` handles only 1190 (it aborts and
  re-issues); `shutdown/tasks/act_on.yaml` accepts 0 and 1190 and throws on 1115,
  although the host is going down.
- The other callers of `pkg_utils` `restart` inherit all of this: `restart-on`,
  `restart-if-pending`, `wu` (`run_round.yaml`), `sfc`, `autologon`, `gcpw`.

## What to change

In `roles/pkg_utils/tasks/restart.yaml`; keep the readiness test and the boot-time
comparison as they are.

1. **Observe the reboot from the controller instead of `win_reboot`** (the shutdown role
   already does it in `wait_offline.yaml`), so no SSH command is pending during the
   shutdown window:
   - read the boot time (as now, `timeout: 120`);
   - send `shutdown.exe /r /t 10 /c <msg>` in a short command with its own `timeout:`
     (60 s); rc 0 = ok; **1190** = a shutdown is already scheduled: decide whether to
     abort and re-issue as `win_reboot` does or to accept it (it may be `/s`, not `/r`:
     prefer abort + re-issue); **1115** = already shutting down: accept and say so; a
     connection lost while sending counts as sent;
   - `meta: reset_connection`;
   - `ansible.builtin.wait_for` delegated to localhost on `ansible_host`/`ansible_port`,
     `state: stopped`, bounded by `win_workman_restart_shutdown_timeout` (new, default
     900 like `win_workman_shutdown_wait_timeout`, sized for update installs at
     shutdown); `failed_when: false`, then decide below;
   - then the existing tail: `wait_for_connection`, boot time > the one read before,
     readiness test, all bounded by `win_workman_restart_timeout` and a task `timeout:`
     on every remote task.
   - The port may never be seen closed (a very fast reboot between two polls, or a
     host behind NAT/port-forward): if `wait_for` times out, check the boot time on a
     new connection before calling the shutdown stuck.
2. **Recognise a shutdown held by servicing.** When the port has stayed open past the
   bound and the boot time is unchanged, run `servicing_state.ps1` (short `timeout:`)
   and, if possible, look for the CBS line `PRESHUTDOWN` since the command and for
   TiWorker CPU time not moving over ~30 s. Fail with an explicit message, e.g.
   `Restart requested at <time> but held by Windows servicing (TiWorker since <time>,
   CBS in PRESHUTDOWN, automatic repair open); the host has not restarted`. Force
   nothing: killing TiWorker or `shutdown /f` is the operator's choice. A slow but
   progressing shutdown (CBS.log being written, TiWorker using CPU) keeps waiting up to
   the bound. A pending-shutdown host also refuses some commands: the diagnosis must not
   fail the task by itself (`failed_when: false`, message built from what was read).
3. **Read servicing before the restart**: `servicing_state` before the command, and
   split its reasons (decided 2026-12-10):
   - **gate** on what does not end by itself at shutdown: an automatic repair open
     since boot, dism/DismHost/sfc running. Wait with `pkg_utils/servicing_wait.yaml`
     up to `win_workman_restart_servicing_wait` (proposed 1800), then fail **without
     sending the reboot**, with the reasons. `win_workman_restart_when_busy:
     fail | force` (default fail) for who wants the reboot anyway;
   - **warn only** on a plain TiWorker session: after a `wu` round or a cumulative
     installed by Windows servicing is at work and the shutdown completes it; failing
     there would break `wu-run` and `sfc`.
   The second report proposed to gate on every busy reason by default; that is the
   part not taken.
4. **`shutdown` role**: accept 1115 in `act_on.yaml` (host already going down) and go on
   to `wait_offline`.
5. **Docs**: `docs/roles/management/restart.md`, `docs/roles/core/pkg_utils.md`
   (row `restart` and variables), `roles/restart/meta/mcp.yaml`, CHANGELOG; in the
   project repo, `docs/` and the skill `win-edulab-mcp` if they describe how restart
   waits.

## How to test

On a test VM (snapshot `baseline`, one Windows VM at a time on a 15 GiB host):

- plain `restart-on`, `restart-if-pending`, and one `wu-run` round with a cumulative
  (long servicing at shutdown, must still succeed): times and output compared with
  v0.13.0;
- held shutdown: reproduce case 2 by keeping TrustedInstaller busy at shutdown (e.g. a
  `DISM /Online /Cleanup-Image /RestoreHealth` with no reachable source, or TiWorker
  suspended with Sysinternals `pssuspend`), then `restart-on`: must fail with the
  servicing message within `win_workman_restart_shutdown_timeout`, not hang; resume the
  process and check the host reboots by itself;
- `shutdown /r /t 600` scheduled by hand, then `restart-on` (1190 path); a shutdown in
  progress, then `restart-on` and `shutdown-on` (1115 path);
- run at `-vvv` once to see which call each wait sits on.

## Second report (2026-12-10)

From the same lab as [wim](wim.md):

- Case 2 in more detail: the automatic repair that held the shutdown had been armed by
  the CBS line `Set pending store consistency check` days before, and started at boot
  together with a cumulative install by Windows; a `wim-repair` started at the same
  minute. The restart was sent while all of that ran.
- `wim-repair` restarts first when `pending_restart` finds a reboot pending (v0.13.0),
  and `pending_restart` does not look at TiWorker: the most frequent case, a cumulative
  installed by Windows, leaves both a pending reboot and TiWorker at work. Covered by
  item 3 here and, since v0.17.0, by the servicing wait of `wim-repair`, which runs
  before that restart.
- Reboots with servicing idle went through on 9 hosts out of 9 in 2–3 minutes.
- Reboots from the Veyon console hit the deep cleanup of the automatic maintenance
  ([servicing](servicing.md)): the same problem outside the runs.
