---
name: win-workman
description: Managing Windows workstations with the collection lineadicomando.win_workman
  - installing, removing or configuring software, Windows Update, locks, shutdown,
  wallpaper and the other roles - through task strings such as chrome-off or
  wu-run-full. Read it before launching anything that takes task strings, or
  to find which role and action does what is asked.
---

# win_workman: task strings

The collection does everything through **task strings**, one per thing to do,
handed to its `dispatcher` role:

```
<role>[-<action>[-<arg>[-<arg>...]]]
```

| Task string | Does |
|---|---|
| `chrome` | install Google Chrome, or bring it to the version of the collection (the default action) |
| `chrome-off` | uninstall it |
| `chrome-info` | report what is installed, change nothing |
| `wu-run-full` | install every Windows update but feature updates |
| `wu-pause-2-w` | pause Windows Update for two weeks |
| `lock-on` | maintenance mode: a banner at the logon screen, and logons restricted |
| `autoshutdown-on-1830` | shut the host down at 18:30 every day, on its own |

- A role name never has a dash (`display_scale`): the dash separates the
  action and its arguments.
- Arguments follow the action: `chrome-on-32bit`, `firefox-on-de` (a
  language), `gcpw-on-nodep` (skip the dependencies); the catalog says
  which a role takes.
- Several task strings in one launch run in order on each host. The
  dispatcher takes a list: a project's playbook usually splits a
  comma-separated answer into it (`chrome,vscode-off,wu-run`); a single
  string with commas given to the dispatcher itself is read as one role
  name and fails.
- A bare role name runs its default action, which for many management roles
  **changes the host**: `wu` is `wu-run` (installs updates and restarts),
  `restart`, `lock`, `chkdsk`, `sfc`, `optimize`, `logoff`, `wallpaper`,
  `web_lock`, `autologon`, `oobe`, `widgets` are `-on`. Write
  the action out.
- An action a role does not have fails the host (a package role says which
  ones it has): read the catalog instead of guessing.

## Which role and which action

The catalog of every role, its actions and the variables that shape them, is
in the files beside this one: read the one of the family you need.

- `roles-software.md`: packages (browsers, editors, office, programming,
  CAD, exam browsers, ...).
- `roles-maintenance.md`: Windows Update (`wu`), the component store and
  install images (`wim`, `uup_wim`, `win_iso`), disk and system repair
  (`chkdsk`, `sfc`, `optimize`), `sysinfo`.
- `roles-management.md`: the other roles that install no package (locks,
  autologon, wake-on-LAN, shutdown and restart, wallpaper, display scale,
  OpenSSH, domain join, file copy, time, Galene).

### Actions every package role has

| Action | Does |
|---|---|
| `on` | install, or upgrade to the version of the collection (usually the default) |
| `off` | uninstall |
| `info` | report the version installed and the state, change nothing |
| `download` | fetch the installer into the controller's storage only |
| `copy` | copy the installer to the host, install nothing |
| `shortcuts` | create the shortcuts again on an installed package |
| `is_present` | fail the host when the package is not installed |

Some roles say otherwise in their notes: `autocadlt2023` has only `off`,
`edge-off` does nothing.

A role with a per-user install (install scopes `usr`) takes
`<role>-usr-<verb>[-<target>[+<target>...]]`; targets are accounts or groups
joined by `+`. Verbs: `on` (the default: stage the installer, each target
installs at its next logon), `off` (each uninstalls at its next logon),
`info`, `apply` (install now for the targets logged on), `purge` (remove the
policy and the staged installer; it fails while a profile still has the
package: `off` and a logon of each user first).

## How to use them

- **Read first.** These only read: `<role>-info`, `wu-scan`,
  `wu-is_paused`, `wim-check`, `wim-scan`, `wim-history`, `sysinfo-*`,
  `w32time-info`, `domain-status`, `file_copy-status`, `scoobe-info`,
  `galene-info`, `uup_wim-search`, `win_iso-info`. Use them to find out the
  state of the hosts, and to compare after a change.
- **Ask before you change**, saying what, on which hosts, and wait for the
  person when your profile asks you to. Users notice:
  - logged off: `lock-on` (unless `win_workman_mode_force_logoff: false`),
    `logoff-on`, `wallpaper-on`, `visual_effects-set`/`-reset`, `restart-*`,
    `shutdown-*`;
  - restarted, whoever is logged on: `wu-run-*` (`wu-run-optional-*` included), `sfc-on`,
    `wim-repair`, `restart-settle` (`win_workman_restart: false` avoids it
    where the role has it);
  - cut off the network: `web_lock-on`;
  - left so until undone: `lock-on` needs a `lock-off`, a `wu-resume` a
    `wu-pause`.
  Riskier, always ask: `openssh-harden`/`-unharden` (may cost the access,
  they roll back on failure), `domain` join and leave, `autologon-on`
  (stores a password on the host), `*-off-full`, any `off` of software in
  use. `wu-reset` is for a person at the PC, not for a launch.
- **Narrow the hosts.** Launch on the group or the hosts that need it (the
  limit of the launch), not on a whole inventory by default.
- **Hosts that are off** are unreachable, not failed: a project may wake them
  first (`wol` is a role and a task string too, and some projects put it
  first in the list). It needs `ansible_mac` in the inventory (and
  `ansible_broadcast`). Just woken, Windows may restart on its own to finish
  prepared updates: `restart-settle` after `wol`, before the work;
  `restart-if-pending` at the end.
- **SSH only.** The hosts are reached with `ansible_connection: ssh` and
  PowerShell; any other connection is refused.
- **On the controller.** `wol`, `win_iso` (needs 7z, genisoimage,
  wimlib-imagex, blkid, twice the ISO free; writes the account's password in
  clear into the ISO) and `galene-build` (needs Go) run on the controller;
  `uup_wim` runs for hours on a Windows host set apart with 60 GB free.
- **Long tasks.** Windows Update, large installers and feature updates take
  tens of minutes and restart the hosts: launch, then follow the run rather
  than waiting in one call.
- **Variables** of the roles (paths, versions, policies) belong to the
  inventory of the lab; the task string chooses only the action and its
  arguments.
- **Notes written for the MCP server.** Some notes of the catalog speak of
  `run_tasks`, its `t=` and `extra_vars`, `background=true` or `-e`: in Fleet
  the task strings are the answer of the template that takes them, the
  variables its extra variables or the inventory's, and every launch runs
  in the background (follow the run).
