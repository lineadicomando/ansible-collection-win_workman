# Code defects found by the documentation audit

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md).

**Status:** found 2026-11-28 by reading the code, none reproduced on a host; re-checked
2026-12-19. Role pages describe the current behaviour. Fix one, test it, delete its
line; fixed ones: [archive](archive.md#code-defects-fixed).

## P3: upgrades that never happen, small faults

- **`googledrive`: `win_workman_googledrive_desktop_shortcut: false` empties
  `shortcuts`** instead of setting `shortcuts_create: false`, so `off` no longer removes
  a shortcut an earlier run created.
- **`brave` has no `kill_processes`**: a running Brave is not closed before uninstall.
- **`services[]` `start_mode` and `state` have no default** in `pkg_act_on`: a schema
  without them fails (documented as required in `pkg_utils.md`).
