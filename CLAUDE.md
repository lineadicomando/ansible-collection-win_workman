# CLAUDE.md

`lineadicomando.win_workman`: Ansible collection managing Windows 11 lab PCs.
Conversation in Italian; code, docs and commits in English. Public repo: no real
site, host, domain or account names in files or commit messages.

## Start of a session

`git pull` (one clone per workstation, not synced). Open work: `TODO.md` is the
index (priority, next step); the full entry is in `docs/todo/<file>.md`, open only
the one you work on. Roles are run and tested from the project `ansible-win_edulab`
beside this repo (its test VMs and MCP servers); it symlinks this tree, so edits take
effect there at once.

## Dispatch in brief

A task string `<role>-<action>-<arg…>` is split on dashes by
`plugins/filter/parse_tasks.py`; `dispatcher` includes the role `argv[0]`, which
dispatches on `argv[1]` (or its schema's `default_action`). Package roles go through
`pkg_utils` (`pkg_workflow` → `pkg_act_<action>`), management roles through their
`tasks/act_<action>.yaml`. **A role name never contains a dash** (`display_scale`).

## Read these instead of grepping `roles/` (94 roles plus `dispatcher`, `pkg_utils`)

| To find out | Read |
|---|---|
| Dispatch, task syntax, standard actions, providers, layout, development (CI, new role, release) | `docs/architecture.md` |
| Which roles exist | `docs/index.md` |
| One role | `docs/roles/{catalog,management,core}/<role>.md`, or `get_role_info` (MCP) |
| Schema fields, global variables, the `tasks_from` toolbox | `docs/roles/core/pkg_utils.md` |
| MCP server | `docs/mcp.md` |

## Working rules

1. **Commits**: English, imperative subject, body with the reasoning.
2. **Reuse the `pkg_utils` toolbox** before writing PowerShell (`profiles`, `logoff`,
   `restart`, `kill`, `detect_sw`, `start_process`, `run_as_system`, …: table in
   `pkg_utils.md`). An `HKCU` setting for every profile: copy `roles/wallpaper/`.
3. **New role**: mirror one of the same family; checklist in
   `docs/architecture.md#adding-a-role`. `meta/mcp.yaml` is required.
4. **`on`/`off` everywhere**: every schema has a `default_action`; other verbs
   (`set`/`reset`) get `on`/`off` as aliases.
5. **Lint is the gate**: `ansible-lint --profile production` on what you touched;
   `python3 tools/fleet_skills.py` after changing a `meta/mcp.yaml`; no templates in
   task names outside `tools/task_names_allowed.txt` (`tools/check_task_names.py`).
6. **Docs follow the code** in the same commit (role page, `meta/mcp.yaml`, index
   row); a finished TODO entry is deleted from `TODO.md` and its file.
7. **Release often**: `tools/release.sh patch|minor [--pin FILE] [--trailer LINE]
   [--dry-run]` (on a clean `main` level with origin). `patch` after a package bump or
   fix, `minor` after a new role, action or default behaviour. One atomic push of
   branch and tag; `--pin` then moves the project's requirements file to the tag. Note
   in `CHANGELOG.md` only what a user must act on.

## PowerShell traps already paid for (both fail silently)

- **`ConvertFrom-Json` does not unroll arrays**: with two or more elements `@(...)`
  and `ForEach-Object` see one object. Use
  `foreach ($x in (ConvertFrom-Json -InputObject $Json))`.
- **`Start-Process -Wait` waits on the job object** (every descendant): it hangs
  after an installer that left a helper running. Do not change it globally (NSIS
  uninstallers need it); wait for the process alone with `-PassThru` +
  `WaitForExit()` and a timeout (`start_process`: `win_workman_exec_wait_tree: false`).
