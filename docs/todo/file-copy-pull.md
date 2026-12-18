# `file_copy-pull` on large directories

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md).

## `file_copy-pull`: slow on many files

**Priority:** P3 — the losses and the output are fixed (v0.32.1)  
**Status:** 2026-12-18: flat loop items, a second try after a dropped connection, the
files still missing listed and failing the host (tested on a VM: sshd stopped for a
minute during a 100-file pull, 5 files lost, all fetched on the second try, log 62 KB).
The path where files stay missing after the second try was not run.

Left:
1. One `fetch` per file takes about 6 s on a test VM (1800 files: 3 hours). Switch to
   the archive path above a file count (one zip, one `fetch`), or say so in the report;
   `roles/file_copy/meta/mcp.yaml` already recommends `archive`.
2. The loop's final result still carries every item's result once (linear): check that
   the summary `run_tasks` returns stays small on thousands of files, and why the MCP
   client dropped on the 380 MB log of 2026-11-05
   ([archive](archive.md#file_copy-pull-incident-2026-11-05)).
