# MCP server

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md).

About the server of the project repo (`ansible-win_edulab`, `mcp/`: `run_powershell`,
`run_playbook`). The collection's own server (`mcp/`: `run_tasks`, `get_role_info`)
keeps a byte-identical copy of `runlog.py`.

## `run_powershell`: `timeout` is ignored with `background=true`

**Priority:** P3 — no harm observed, but a hung background run is never killed  
**Status:** found 2026-10-08; still open (checked 2026-12-16: project
`mcp/server.py:416` calls `start_run` without `timeout`)

A `DISM /StartComponentCleanup` started with `background=true` and `timeout=3600` ran
65 minutes. The schema says `timeout` is "Seconds before the run is killed", with no
exception. The chain: `start_run` in `mcp/ansible_runner.py` takes no `timeout`;
`start_logged` in `mcp/runlog.py` accepts one and hands it to the supervisor; the
synchronous branch passes it to `run_raw`.

Decide first: the default (300 s) would kill most background runs, which are
background because they are long. Either apply it to a background run only when the
caller sets it, or state in the schema that it does not apply there. `run_tasks` and
`run_playbook` take no `timeout`: unbounded by design. Killing `ansible` on the
controller does not stop a `dism.exe` or installer already running on the host: check
that before relying on the timeout to clean up.
