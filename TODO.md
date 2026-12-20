# TODO

Backlog index of the collection: one row per entry and its next step; the full entry
(cause, evidence, change, test) is in the linked `docs/todo/` file: open only that one.
Closed history: [archive](docs/todo/archive.md). All entries re-checked against the code
on 2026-12-19 (v0.40.0; not re-run on a host). Done: delete row and section; touched:
date its **Status** line.

**P1** production or correctness bug, do next · **P2** code never exercised, do before
relying on it · **P3** improvement or waiting on something · **On hold** blocked until
the entry's condition changes.

| P | Entry | File | Next step |
|---|---|---|---|
| P2 | `openssh-update`: first run on a production host | [openssh](docs/todo/openssh.md) | Wait for a Win32-OpenSSH release newer than 10.4.0.0p1-Preview; then bump, VM, one PC, the lab |
| P3 | `wim-history`: the first log line naming each component a scan found damaged | [servicing](docs/todo/servicing.md) | Needs a host with a Repairable store |
| P3 | `file_copy-pull`: output size on thousands of files fetched one by one | [file-copy-pull](docs/todo/file-copy-pull.md) | Check the MCP summary stays small with `archive: false`; a second try for the zip path if a lab needs it |
| P3 | Review 2026-12: small faults | [review-2026-12](docs/todo/review-2026-12.md) | On demand |
| P3 | Windows recent items off for every program (what `*-history-off` leaves) | [management](docs/todo/management.md) | `NoRecentDocsHistory` / `ClearRecentDocsOnExit`; check Quick Access first |
| P3 | `vlc-data-rm`: full reset of VLC's per-user data | [vlc](docs/todo/vlc.md) | `data` action with the `rm` verb, reusing the Recent and jump list part of `rm_history.yaml` |
| P3 | Wait mode for the helper uninstall in `pkg_act_off` | [package-workflow](docs/todo/package-workflow.md) | Only when a hang is observed |
| P3 | `version_file`: a program found only that way cannot be removed | [package-workflow](docs/todo/package-workflow.md) | No fix designed; choose vendor uninstaller fallback or an `info` warning |
| P3 | `usr`: fewer round trips in `usr-on` | [usr](docs/todo/usr.md) | Fewer remote tasks: agent as a parameter with a hash check, no payload `win_file` (list in the entry) |
| P3 | `usr`: test several policies at once | [usr](docs/todo/usr.md) | Blocked on a second `usr` role |
| P3 | `usr`: a role with both scopes | [usr](docs/todo/usr.md) | When a dual-scope package is needed |
| P3 | `usr`: `usr-purge` with copies still installed | [usr](docs/todo/usr.md) | Refuse while profiles still hold the package; `win_workman_usr_purge_force` to override |
| P3 | `usr`: agent log rotation | [usr](docs/todo/usr.md) | Small; not urgent |
| P3 | `usr`: adopt more per-user packages | [usr](docs/todo/usr.md) | On demand |
| P3 | `scoobe`: confirm that `off` keeps the page away after a cumulative | [management](docs/todo/management.md) | Observe a lab PC after the next cumulative update |
| P3 | Reboots from Veyon during servicing | [servicing](docs/todo/servicing.md) | A note in the `veyon` docs; look for a custom restart command |
| P3 | `wim-repair`: the `esd:`, `iso:` and folder forms of the source, not or barely exercised | [management](docs/todo/management.md) | `iso:` with an ISO holding `install.esd` on a VM; decide whether the folder form stays documented |
| P3 | `web_lock`: allow or block lists of sites | [management](docs/todo/management.md) | Design the filtering proxy (allowlist by name, SNI check), then a `web_lock-on-list` mode |
| P3 | `veyon`: manage the predefined applications and websites | [management](docs/todo/management.md) | Variables for both lists, written to the global configuration by `veyon-config` |
| P3 | Defects found reading the code: packages that never upgrade, small faults | [code-defects](docs/todo/code-defects.md) | `googledrive` `desktop_shortcut: false` empties `shortcuts`; then `brave` `kill_processes`, `services[]` defaults |
| On hold | `wu-run`: retry paths not seen in a lab (a WUA download code, a failed search) | [management](docs/todo/management.md) | Busy, events and stalled-download paths done on a VM; resume on a lab report of a round failed on a download code or a search |
| On hold | AutoCAD: end-to-end validation on a real host | [autocad](docs/todo/autocad.md) | No host with AutoCAD left; resume only if a lab needs it again |
| On hold | AutoCAD: promote `odis_uninstall` and `find_products` to `pkg_utils` | [autocad](docs/todo/autocad.md) | After the end-to-end validation |
