# `ansible_user` read as a variable

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md).

## `ansible_user` under `--user`: exercise the fix

**Priority:** P2  
**Status:** fixed in the code 2026-12-01, not run on a Windows host yet

cockpit-fleet passes the template's SSH user as `--user`. Measured on ansible-core
2.20.4 (localhost): `ansible_user` is then defined in the arguments of a task, in `when`
and in the `vars` of an include, not in a task name nor in a `loop`.

- `ping`: the name is plain text (`tools/check_task_names.py` keeps it so).
- `openssh`: the loop over the directives failed, after the managed directives had been
  taken out of the `Match` blocks and before `sshd` was restarted; `unharden` failed too.
  `harden_handler` now reads the account with `set_fact` first and `harden` asserts it.
- `win_iso`: user and password default to empty and `build` names the variables.

### How to test

With an inventory without `ansible_user`, on a test VM: `ping`, `openssh-harden` and
`openssh-unharden` with `-u <user>` (no warning; `AllowUsers` names that user), then
`openssh-harden` with neither (the message, `sshd_config` unchanged). The same `ping`
template in cockpit-fleet. Delete this entry when done.
