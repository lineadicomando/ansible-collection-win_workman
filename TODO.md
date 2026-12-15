# TODO

Backlog of the `lineadicomando.win_workman` collection. This file is the index: one
row per entry, with what to do next. The full entry (cause, evidence, what to change,
how to test) is in the linked file under `docs/todo/`; open only the one you work on.
Closed history worth keeping: [archive](docs/todo/archive.md).

Every entry was re-checked against the code on 2026-12-15 at v0.22.4 (`c8b8e3b`):
files, variables and line references read in the tree, upstream releases checked for
`openssh` and `zed`; nothing was re-run on a host. When an entry is done, delete its
row and its section; when you touch one, update its **Status** line with the date.

- **P1** — affects the labs in production or is a correctness bug; do next.
- **P2** — merged or written code that has never been exercised; do before relying on it.
- **P3** — improvements, refactoring, work that waits on something else.
- **On hold** — suspended: nothing can be done until the condition in the entry changes.

| P | Entry | File | Next step |
|---|---|---|---|
| P1 | Review 2026-12: security and lock-out (directories in `C:\` writable by users, `openssh-harden`, `autologon` defaults, `web_lock` over WinRM) | [review-2026-12](docs/todo/review-2026-12.md) | `secure_dir` for `C:\Autodesk`, `C:\Temp`, `C:\win_iso`; then `openssh-harden` |
| P1 | Review 2026-12: wrong result with no error (`off` never verifies, `privacy-off`, `shutdown` 1190, `wu` retry, PFRO reboots, …) | [review-2026-12](docs/todo/review-2026-12.md) | `privacy-off` and `shutdown` 1190 (small), then the `off` verify |
| P2 | Review 2026-12: known-case failures (`usr`, hives left loaded, WinRM readiness, MCP server, …) | [review-2026-12](docs/todo/review-2026-12.md) | After the P1 sections |
| P3 | Review 2026-12: small faults | [review-2026-12](docs/todo/review-2026-12.md) | On demand |
| P2 | `openssh-update`: first run on a production host | [openssh](docs/todo/openssh.md) | Wait for a Win32-OpenSSH release newer than 10.4.0.0p1-Preview; then bump, VM, one PC, the lab |
| P2 | `usr`: test a version upgrade | [usr](docs/todo/usr.md) | Bump zed 1.29.3 → upstream latest (1.32.0 on 2026-12-15) and test it as the upgrade on a VM with 1.29.3 |
| P2 | `wu-run`: retry paths not exercised (event codes, download retry, a full retried run) | [management](docs/todo/management.md) | On a VM: a competing `UsoClient StartInstall` (busy), HTTPS blocked *after* the search (download) |
| P2 | `wim-scan`/`wim-repair`: versions of the damaged components and the source that fits | [wim](docs/todo/wim.md) | Parse the version from the `CSI Payload Corrupt` lines already matched; flag those older than the build |
| P2 | `servicing_state`: pending consistency check, WU install, deep cleanup | [servicing](docs/todo/servicing.md) | Add `pending_check` from the CBS.log tail; check `IsBusy` from a network logon |
| P2 | `wim-history`, then the `wu-run` report: what Windows did to the store | [servicing](docs/todo/servicing.md) | One CBS/CbsPersist parser (`.cab` included) in `pkg_utils/files/`; P1 if the deep cleanup deletes repaired files again |
| P2 | `file_copy-pull`: large directories lose files and flood the output | [file-copy-pull](docs/todo/file-copy-pull.md) | Slim the loop items, retry fetch, list missing files |
| P2 | Defects found reading the code: wrong results with no error (`display_scale-set-100`, `vcredist14-off`, …) | [code-defects](docs/todo/code-defects.md) | Fix and test one at a time, `display_scale` first |
| P3 | `vlc-rm-data`: full reset of VLC's per-user data | [vlc](docs/todo/vlc.md) | Second target of `vlc-rm`, reusing the Recent and jump list part of `rm_history.yaml` |
| P3 | Wait mode for the helper uninstall in `pkg_act_off` | [package-workflow](docs/todo/package-workflow.md) | Only when a hang is observed |
| P3 | veyon `config`: a crashing `veyon-cli` export reads as a missing key | [package-workflow](docs/todo/package-workflow.md) | Check the exported file, not `$LASTEXITCODE`, in `import_keys.yaml`; only if a 4.10.x lab needs it |
| P3 | `version_file`: a program found only that way cannot be removed | [package-workflow](docs/todo/package-workflow.md) | No fix designed; choose vendor uninstaller fallback or an `info` warning |
| P3 | `usr`: fewer round trips in `usr-on` | [usr](docs/todo/usr.md) | Fewer remote tasks: agent as a parameter with a hash check, no payload `win_file` (list in the entry) |
| P3 | `usr`: test several policies at once | [usr](docs/todo/usr.md) | Blocked on a second `usr` role |
| P3 | `usr`: a role with both scopes | [usr](docs/todo/usr.md) | When a dual-scope package is needed |
| P3 | `usr`: `usr-purge` with copies still installed | [usr](docs/todo/usr.md) | Refuse while profiles still hold the package; `win_workman_usr_purge_force` to override |
| P3 | `usr`: agent log rotation | [usr](docs/todo/usr.md) | Small; not urgent |
| P3 | `usr`: adopt more per-user packages | [usr](docs/todo/usr.md) | On demand |
| P3 | `autoshutdown`: implement the `nouser` mode | [management](docs/todo/management.md) | Session check on the host, inside the scheduled task |
| P3 | `optimize`: an analysis alone, without defragmenting HDDs | [management](docs/todo/management.md) | An action `optimize-analyze` (`Optimize-Volume -Analyze`), then the skills of win_edulab |
| P3 | `scoobe`: confirm that `off` keeps the page away after a cumulative | [management](docs/todo/management.md) | Observe a lab PC after the next cumulative update |
| P3 | `wim`: document which source repairs what; the copy left on the host | [wim](docs/todo/wim.md) | Docs of `wim` and `meta/mcp.yaml` (correct the `StartComponentCleanup` advice); the copy is fixed in the project playbook |
| P3 | Reboots from Veyon during servicing | [servicing](docs/todo/servicing.md) | A note in the `veyon` docs; look for a custom restart command |
| P3 | `wim-repair`: the `esd:`, `iso:` and folder forms of the source, not or barely exercised | [management](docs/todo/management.md) | `iso:` with an ISO holding `install.esd` on a VM; decide whether the folder form stays documented |
| P3 | `web_lock`: allow or block lists of sites | [management](docs/todo/management.md) | Design the filtering proxy (allowlist by name, SNI check), then a `web_lock-on-list` mode |
| P3 | `veyon`: manage the predefined applications and websites | [management](docs/todo/management.md) | Variables for both lists, written to the global configuration by `veyon-config` |
| P3 | Remove the `secure_ssh` alias | [openssh](docs/todo/openssh.md) | Overdue (still in v0.22.4): remove it in the next minor, with the variable fallbacks |
| P3 | Defects found reading the code: packages that never upgrade, small faults | [code-defects](docs/todo/code-defects.md) | A versioned source for `nircmd`; the manifest fixes in one pass (then `fleet_skills.py`); then the rest |
| P3 | `run_powershell`: `timeout` is ignored with `background=true` | [mcp-server](docs/todo/mcp-server.md) | Decide the default for background runs, then pass `timeout` through `start_run` (project repo `mcp/`) |
| On hold | AutoCAD: end-to-end validation on a real host | [autocad](docs/todo/autocad.md) | No host with AutoCAD left; resume only if a lab needs it again |
| On hold | AutoCAD: promote `odis_uninstall` and `find_products` to `pkg_utils` | [autocad](docs/todo/autocad.md) | After the end-to-end validation |
