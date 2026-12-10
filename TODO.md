# TODO

Backlog of the `lineadicomando.win_workman` collection. This file is the index: one
row per entry, with what to do next. The full entry (cause, evidence, what to change,
how to test) is in the linked file under `docs/todo/`; open only the one you work on.

Every entry was re-checked against the tree on 2026-12-03 at `7380c45` (v0.11.1; code
read, upstreams checked where an entry waits on one; what only a host can tell was not
repeated). When an entry is done, delete its
row and its section; when you touch one, update its **Status** line with the date.

- **P1** — affects the labs in production or is a correctness bug; do next.
- **P2** — merged or written code that has never been exercised; do before relying on it.
- **P3** — improvements, refactoring, work that waits on something else.

| P | Entry | File | Next step |
|---|---|---|---|
| P1 | `restart`: a reboot held by servicing hangs the run (`reboot_timeout` does not bound a hung command) | [restart](docs/todo/restart.md) | Get the case-2 run log and timeout value from Fleet; then watch the reboot from the controller, fail with the servicing reason, accept 1115; gate on repair/DISM before the reboot, warn on TiWorker |
| P1 | `wim-repair` runs beside Windows servicing and has no time limit | [wim](docs/todo/wim.md) | `servicing_wait` before the repair and its restart; `async` with `win_workman_wim_repair_timeout` (check `async` with `become_user: SYSTEM` first) |
| P1/P3 | AutoCAD: end-to-end validation on a real host (P1 only before a rollout) | [autocad](docs/todo/autocad.md) | `autocadlt2026-on`, `autocadlt2023-off-full`, `autocadlt2026-off-full` on a real host |
| P2 | Verify the upgrade path of the `uninstall_before_upgrade` roles | [package-workflow](docs/todo/package-workflow.md) | Upgrade from the previous release on a VM: postman, winscp, inkscape (putty, mysql_server, veyon done) |
| P2 | `pkg_act_off` does not stop declared services | [package-workflow](docs/todo/package-workflow.md) | Call `services_stop` in `pkg_act_off` as `pkg_act_on` does |
| P2 | Remote tmp ACL: exercise the paths not run yet | [package-workflow](docs/todo/package-workflow.md) | One `wu` optional-update run, one `win_iso` build |
| P2 | `openssh-update`: first run on a production host | [openssh](docs/todo/openssh.md) | At the next Win32-OpenSSH release: VM, one PC, then the lab |
| P2 | `usr`: test a version upgrade | [usr](docs/todo/usr.md) | Install an older zed, then the current one, and check the agent upgrades it |
| P2 | `wu-run`: retry paths not exercised (event codes, download retry, a full retried run) | [management](docs/todo/management.md) | Provoke a busy and a download failure during a run on a VM |
| P2 | `wim-scan`/`wim-repair`: versions of the damaged components and the source that fits | [wim](docs/todo/wim.md) | Parse the version from the `CSI Payload Corrupt` lines already matched; flag those older than the build |
| P2 | `servicing_state`: pending consistency check, WU install, deep cleanup | [servicing](docs/todo/servicing.md) | Read the CBS.log tail; check `IsBusy` from a network logon |
| P2 | `wim-history`, then the `wu-run` report: what Windows did to the store | [servicing](docs/todo/servicing.md) | One CBS/CbsPersist parser (`.cab` included) in `pkg_utils/files/`; P1 if the deep cleanup deletes repaired files again |
| P2 | `file_copy-pull`: large directories lose files and flood the output | [file-copy-pull](docs/todo/file-copy-pull.md) | Slim the loop items, retry fetch, list missing files |
| P2 | Defects found reading the code: wrong results with no error (`display_scale-set-100`, `vcredist14-off`, …) | [code-defects](docs/todo/code-defects.md) | Fix and test one at a time |
| P3 | Wait mode for the helper uninstall in `pkg_act_off` | [package-workflow](docs/todo/package-workflow.md) | Only when a hang is observed |
| P3 | veyon `config`: a crashing `veyon-cli` export reads as a missing key | [package-workflow](docs/todo/package-workflow.md) | Check the exported file, not `$LASTEXITCODE`, in `import_keys.yaml`; only if a 4.10.x lab needs it |
| P3 | `version_file`: a program found only that way cannot be removed | [package-workflow](docs/todo/package-workflow.md) | No fix designed |
| P3 | `usr`: fewer round trips in `usr-on` | [usr](docs/todo/usr.md) | Fewer remote tasks: agent as a parameter with a hash check, no payload `win_file` (list in the entry) |
| P3 | `usr`: test several policies at once | [usr](docs/todo/usr.md) | Blocked on a second `usr` role |
| P3 | `usr`: a role with both scopes | [usr](docs/todo/usr.md) | When a dual-scope package is needed |
| P3 | `usr`: `usr-purge` with copies still installed | [usr](docs/todo/usr.md) | Refuse while profiles still hold the package; `win_workman_usr_purge_force` to override |
| P3 | `usr`: agent log rotation | [usr](docs/todo/usr.md) | Small; not urgent |
| P3 | `usr`: adopt more per-user packages | [usr](docs/todo/usr.md) | On demand |
| P3 | AutoCAD: promote `odis_uninstall` and `find_products` to `pkg_utils` | [autocad](docs/todo/autocad.md) | After the end-to-end validation |
| P3 | `autoshutdown`: implement the `nouser` mode | [management](docs/todo/management.md) | Session check on the host, inside the scheduled task |
| P3 | `optimize`: an analysis alone, without defragmenting HDDs | [management](docs/todo/management.md) | An action `optimize-analyze` (`Optimize-Volume -Analyze`), then the skills of win_edulab |
| P3 | `scoobe`: confirm that `off` keeps the page away after a cumulative | [management](docs/todo/management.md) | Observe a lab PC after the next cumulative update |
| P3 | `wim`: document which source repairs what; the copy left on the host | [wim](docs/todo/wim.md) | Docs of `wim` and `meta/mcp.yaml`; the copy is fixed in the project playbook |
| P3 | Reboots from Veyon during servicing | [servicing](docs/todo/servicing.md) | A note in the `veyon` docs; look for a custom restart command |
| P3 | `wim-repair`: the `esd:`, `iso:` and folder forms of the source, not or barely exercised | [management](docs/todo/management.md) | `iso:` and `esd:` on a VM; decide whether the folder form is still worth documenting now that `uup_wim` exists |
| P3 | `web_lock`: allow or block lists of sites | [management](docs/todo/management.md) | Design the filtering proxy (allowlist by name, SNI check), then a `web_lock-on-list` mode |
| P3 | `veyon`: manage the predefined applications and websites | [management](docs/todo/management.md) | Variables for both lists, written to the global configuration by `veyon-config` |
| P3 | Remove the `secure_ssh` alias | [openssh](docs/todo/openssh.md) | Overdue (still in v0.14.0): remove it in the next minor, with the variable fallbacks |
| P3 | Defects found reading the code: packages that never upgrade, small faults | [code-defects](docs/todo/code-defects.md) | A versioned source for `nircmd`; then the rest |
| P3 | `run_powershell`: `timeout` is ignored with `background=true` | [mcp-server](docs/todo/mcp-server.md) | Pass `timeout` to `start_run` (project repo `mcp/`) |
