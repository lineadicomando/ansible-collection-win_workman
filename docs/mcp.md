# MCP server

`mcp/server.py` ("win-workman") exposes the collection to MCP clients over stdio. It
reads the role manifests (`roles/<role>/meta/mcp.yaml`) live, so a changed manifest
needs no restart, and runs tasks through the collection playbook
([entry points](architecture.md#entry-points)).

```
MCP client ─stdio─► mcp/server.py
                     ├─ get_role_info          → mcp/roles.py reads meta/mcp.yaml
                     ├─ run_tasks              → ansible-playbook lineadicomando.win_workman.win_workman
                     └─ run_status / wait_run  → mcp/runlog.py, the run logs
```

| File | Does |
|---|---|
| `server.py` | tool schemas and dispatch |
| `roles.py` | `list_roles`, `get_role_info`; also used by `tools/fleet_skills.py` |
| `runner.py` | builds and validates the `ansible-playbook` command |
| `runlog.py` | logged, supervised runs; byte-identical copy in the project repo (`ansible-win_edulab/mcp/`) |

## Setup

Python 3.12+, `pip install -r mcp/requirements.txt` (`mcp`, `jsonschema`, `pyyaml`),
`ansible-playbook` in `PATH`, the collection installed or symlinked.

| Environment | Meaning |
|---|---|
| `ANSIBLE_PROJECT_ROOT` | required: project with `inventories/<name>/hosts.yaml` |
| `ANSIBLE_MCP_LOG_DIR` | optional: log directory, default `<root>/logs` |

```json
{
  "mcpServers": {
    "win-workman": {
      "command": "python",
      "args": ["/path/to/ansible-collection-win_workman/mcp/server.py"],
      "env": { "ANSIBLE_PROJECT_ROOT": "/path/to/your/ansible-project" }
    }
  }
}
```

Each run writes `<logs>/<timestamp>-<label>.log` while it runs, repoints
`<logs>/latest.log` at it as soon as it starts, and creates `<log>.done` when it ends
(what a client waits on). While it runs, `<log>.pid` names its runner: a log whose
runner died before the end marker reads as ended (exit code -1, `runner gone`), not as
running forever. The directory and the logs are private to their owner (`0700`); the last 50 runs
are kept, older logs with their `.done` and `.pid` are deleted as new runs start. Secrets passed as
`sensitive_vars` are masked in the log. A background run is supervised by a detached
process, so it goes on (and gets its `.done`) if the server stops.

## Tools

### `get_role_info(role)`

Returns, from the manifest: `display_name`, `common_actions` (each with `handled_by`:
`pkg_utils` or the role when it reimplements the action, and `default`),
`custom_actions`, `defaults` (variable, type, default, description), `notes`; for
package roles `install_scopes` (`sys`, `usr`), and `usr_actions` when `usr` is one.

### `run_tasks`

| Parameter | Default | Meaning |
|---|---|---|
| `t` | required | task strings, e.g. `["chrome-info", "vlc-off"]` |
| `l` | `win_managed` | limit (host or group); `lab_win` in an inventory that still has only the old name. `all` reaches every host of the inventory, a DC too: only when asked |
| `inventory` | `school` | name under `inventories/` (`<name>/hosts.yaml`); a path or a missing inventory is refused with the list of inventories. Every refusal comes back marked `isError` |
| `extra_vars` | — | role variables as extra vars, every string passed `!unsafe` (data, never templated); `t`, `todo`, `todo_list`, `win_workman_tasks`, names starting with `_`, `ansible_*` and names that are not identifiers refused |
| `sensitive_vars` | — | like `extra_vars`, for secrets: passed in a private temp file, masked in log, output and preview |
| `forks` | Ansible's (5) | hosts in parallel (1–100); set it to the host count for a whole lab |
| `preview` | `false` | return the command, run nothing |
| `background` | `false` | return a run id at once; follow it with `run_status` / `wait_run` |

### `run_status(run="latest", since_line=0, max_lines=200)`

New output of a background run since a line, and whether it is still running.

### `wait_run(run="latest", timeout=900, since_line=0, max_lines=200)`

Blocks until the run ends or `timeout` (5–3600 s) runs out, then returns the output;
a run still going is marked so, with the line to resume from.

### Size of a result

A tool result carries at most 40000 characters of output, and 4000 of one line (the
middle of a longer line is left out). `run_tasks` keeps the start and the end of a longer
output, and says how many lines are missing; `run_status` and `wait_run` stop earlier than
`max_lines` and give the `since_line` to go on from. The log on disk is always complete.

## Role manifest (`meta/mcp.yaml`)

Every role has one. Without it the role is still listed (from `roles/`), but
`get_role_info` and the skill of cockpit-fleet (`.fleet/skills/win-workman/`, written
from the manifests by `python3 tools/fleet_skills.py`; CI runs it with `--check`)
show no custom actions, variables or notes.

```yaml
display_name: Google Chrome
custom_actions:                 # package roles: beyond the standard actions; others: all
  - name: privacy
    description: Apply the privacy policies
defaults:                       # user-overridable variables (defaults/main.yaml)
  - var: win_workman_chrome_shortcuts
    type: bool                  # bool | str | int | list | dict
    default: false
    description: Create shortcuts on Desktop and Start Menu
notes: >
  Free text for the assistant: argument tokens, side effects, traps.
```

The standard package actions are not listed: `roles.py` derives them from
`roles/pkg_utils/vars/main.yaml` for a role whose `tasks/main.yaml` includes
`pkg_workflow`, minus those its install scopes exclude. A standard action is reported
as reimplemented (`handled_by` the role) when it is listed in `custom_actions`, which
gives it a description, or when the role has an `act_<action>.yaml` that its
`tasks/main.yaml` names.
