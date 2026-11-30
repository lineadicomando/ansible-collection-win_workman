# `galene` and the access tokens

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md).

## `galene`: the access tokens end up in the run logs

**Priority:** P2 — low severity (see *Impact*), but every `galene-on` writes tokens to
the logs  
**Status:** found 2026-11-30 from a cockpit-fleet run of `galene-on-master`; cause read
in the tree at `8cbf49a` and reproduced on the controller, fix not written

### Cause

`community.windows.win_shortcut` returns the shortcut's arguments in its result
(`args`), and the role puts `?token=…` there. The tasks that create the shortcuts
have no `no_log`. cockpit-fleet's `lineadicomando.fleet.events` callback drops
`invocation` from a result but not `args`, and it masks only the values of its own
secrets (files `fleet_*`): it cannot know a token derived in the role.

### Where it is written

| Task, in `roles/galene/tasks/` | Token | Ansible output, no `-v` | With `-v` | Fleet events |
| --- | --- | --- | --- | --- |
| `master_on.yaml`, *Master shortcut on the public desktop* | master | no | yes | yes |
| `client_on.yaml`, *Client shortcut on the public desktop* | client | no | yes | yes |
| `client_info.yaml`, *Show the Galène client state* | client | yes | yes | yes |

In `client_info.yaml` the token is in `shortcut_arguments` and, when the shortcut
differs, in `issues` (`shortcut points elsewhere: …`). The result of *Check the Galène
client* carries the same values, and its `Expected` parameter holds the whole URL
(`invocation`, shown from `-vvv`).

Read and found clean: `secret.yaml` and *Write the access tokens* have `no_log`;
`master_info.yaml` reports only the number of tokens.

Reproduced with a stand-in module that returns `args` like `win_shortcut`, the real
Fleet callback and a fake token: the token is in `events.jsonl` at verbosity 0 and in
the output with `-v`; with `no_log: true` the result is censored in both. Not run
against a Windows VM.

### Impact

- Fleet events need at least the operator role.
- The master's token gives `op`, `present` and `message` in the room to whoever
  reaches the master; a client's token only watches and listens. Neither gives access
  to Windows.
- Tokens expire in 2099 and are the same on every run, so one that reached a log stays
  valid until the secret changes.
- The token is in the `.lnk` on the public desktop anyway: `no_log` closes the logs,
  not the shortcut.

### What to change

1. `no_log: true` on the two shortcut tasks.
2. `client_info.yaml`: compare the real arguments on the host, then mask the token
   (`-replace 'token=[^&\s]+', 'token=***'`) in `shortcut_arguments` and in `issues`;
   `no_log: true` on *Check the Galène client* for its parameters. The debug task still
   shows the masked report. The cost is that a failure of that task is censored too.
   With both sides masked a wrong token reads like the right one, so give it an issue
   text of its own (`token differs: run galene-on again`).
3. `docs/roles/catalog/galene.md`, *Access tokens*: say how to change them. Delete
   `win_workman_galene_secret_file` on the controller, then run `galene-on-master` and
   `galene-on` on the clients. Do it after the fix on an inventory whose logs already
   hold tokens: before, the new ones would be logged again.

### How to test

On the test VMs, with `teacher` as master and one student as client:

- run `galene-on-master`, `galene-on`, `galene-info-master` and `galene-info` with
  `-vvv`, with the Fleet events callback enabled (`ANSIBLE_CALLBACKS_ENABLED`,
  `FLEET_EVENTS_FILE`);
- `grep -E 'token=[0-9a-f]{32}'` finds nothing in the output and in the events, and
  neither do the two tokens themselves, computed from the secret file;
- both shortcuts still carry the right token and open the room;
- `galene-info` reports `ok` on a good shortcut, and the issue, without the token, on
  one with a changed token and on one pointing to another host.
