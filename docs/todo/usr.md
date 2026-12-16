# Per-user deferred install (`usr`)

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md).

Implemented and validated 2026-09-16 with local and Samba AD domain users; `zed` is
still the only `usr` role (checked 2026-12-16). Before opening any file, load what
already maps it:

- **Skills** (project repo, `.claude/skills/`): `win-workman-pkg-utils` (*Per-user
  install (`usr`): file map*), `win-workman-schema` (the `usr` block),
  `win-workman-task-syntax`, `win-workman-pkg-test` (*Testing a per-user (`usr`)
  role*), `win-workman-new-role` (per-user checklist).
- **Design**: `docs/roles/core/pkg_utils.md`, *Per-user deferred install (`usr`)*.
- **Regression test**: `tests/usr_zed.yaml` in the project repo (builds the domain via
  `tests/samba_dc.yaml`, asserts every step); long, run it in the background.
- Already measured, do not re-investigate: S4U task principals for another user are
  always denied; a `Password` principal needs the password and SeBatchLogonRight; the
  `BUILTIN\Users` + AtLogOn principal runs in the user's session and
  `Start-ScheduledTask` on it hits every interactive session; domain users and groups
  share the `S-1-5-21-` prefix (`LookupAccountSid` tells them apart).

## Fewer round trips in `usr-on`

**Priority:** P3 — performance only; ~90 s per host is tolerable with one `usr` role  
**Status:** proposed, measured 2026-09-16; task list re-read 2026-12-16 (after `ccac93e`)

Each `win_powershell` task costs 10-20 s on the domain-joined VMs. `usr-on` runs eight
remote tasks (nine round trips): `pkg_usr_stage.yaml` (the shared `secure_dir.yaml` for
the tree and its ACL, a `win_file` loop over `policies` and `payload`, agent
`win_copy`, task registration script), then `pkg_usr_on.yaml` (payload `win_file`,
payload `win_copy`, `pkg_usr_policy.yaml`, prune script); `usr-off` runs the stage and
the policy (six round trips).

**Plan:** (1) one script for the subfolders and the task registration, with the agent
content as a parameter (`lookup('file', 'usr_agent.ps1')`, ~9 KB) written only when
its hash differs, dropping the stage `win_file` loop and the agent `win_copy`; keep
`secure_dir.yaml`, now shared with `remote_tmp` and PortableApps, unless its items
can be passed to that script; (2) drop the payload `win_file` (`win_copy` creates
parents); (3) fold the prune into the policy script (optional `KeepVersion`). Keep
payload before policy: the agent must never see a policy whose installer is missing.
Result: about 5 round trips for `on`, 4 for `off`. Idempotency check: `zed-usr-on`
twice, `changed=0` the second time.

## Test several policies at once

**Priority:** P3 — blocked until a second `usr` role exists (see *Adopt*)  
**Status:** proposed

The agent applies `policies\*.json` in name order, one run per session (mutex
`Local\win_workman_usr_agent`); `usr-apply` reports only its own schema's receipt.
Verify: two roles `usr-on`, one logon, both receipts `ok`; `usr-purge` of one leaves
the task and the other policy (`remaining_policies`), purge of the second removes the
tree.

## A role with both scopes

**Priority:** P3 — do it when a dual-scope package is actually needed  
**Status:** proposed

No schema has both `package` and `usr`; *Validate install scope* in
`pkg_workflow.yaml:31-37` and `install_scopes` in `mcp/roles.py:74` appear to accept it
already (read 2026-12-16): confirm with the first dual-scope role. Candidate:
`vscode` (`VSCodeUserSetup-x64-<ver>.exe`; the API
`https://update.code.visualstudio.com/api/update/win32-x64-user/stable/latest` gives
`url`, `productVersion`, `sha256hash`). Check first by a manual install: the HKCU
uninstall key name (Inno `_is1`, AppId differs from the system setup) and whether the
user setup warns or aborts when the system install is present (then the scopes are
mutually exclusive per host, and documented so).

## `usr-purge` with copies still installed

**Priority:** P3 — only bites on an explicit purge; the manual sequence works  
**Status:** proposed

`usr-purge` removes policy and payload but leaves untracked copies in profiles; today
the way is `usr-off`, a logon (or `usr-apply`) per user, then `usr-purge`. Make purge
refuse while any profile has the package, listing who (per-profile read of
`pkg_usr_info.yaml`). Override with `win_workman_usr_purge_force: true`, not a task
token: purge rejects inline arguments (`pkg_act_usr.yaml`, *Reject targets for
usr-purge*).

## Agent log rotation

**Priority:** P3 — at 4-6 lines per logon the log takes years to reach 1 MB  
**Status:** proposed — small; not in `usr_agent.ps1` (checked 2026-12-15)

`%LOCALAPPDATA%\win_workman\usr-agent.log` grows forever. In `files/usr_agent.ps1`,
after `$logFile` is set: above ~1 MB move it to `usr-agent.log.1` (overwrite). Hosts
get agent changes at the next `usr-on`/`usr-off` (*Deploy usr agent*).

## Adopt more per-user packages

**Priority:** P3 — on demand; also unblocks *Test several policies at once*  
**Status:** proposed

Candidates, none checked: Obsidian, GitHub Desktop, Discord, Spotify, Cursor, Microsoft
Teams (new). Qualifies if the installer, run silently as `maint` over SSH, lands in
`maint`'s `%LOCALAPPDATA%` with an HKCU uninstall key (that name is
`usr.uninstall_key`). Squirrel installers (GitHub Desktop, Discord) register under the
app name and uninstall with `Update.exe --uninstall`: check that `UninstallString` runs
as is, since the agent runs it with `usr.uninstall_args` and waits for the key to go.
Procedure: skill `win-workman-new-role`; test with a copy of `tests/usr_zed.yaml`.
