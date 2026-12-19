# `file_copy-pull` on large directories

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md).

## `file_copy-pull`: slow on many files

**Priority:** P3 — the losses and the output are fixed (v0.32.1)  
**Status:** 2026-12-19: a directory of more than
`win_workman_file_copy_pull_archive_above` (20) files without `archive` goes through one
zip, extracted on the controller (v0.40.0; tested on a VM: 30-file folder, the tree
identical to the one-by-one fetch, a second run writes only the changed file). Before:
flat loop items, a second try after a dropped connection, the files still missing listed
and failing the host (v0.32.1). The path where files stay missing after the second try
was not run.

Left:
1. The loop's final result still carries every item's result once (linear): check that
   the summary `run_tasks` returns stays small on thousands of files fetched one by one
   (`archive: false`, or the threshold at 0), and why the MCP client dropped on the
   380 MB log of 2026-11-05
   ([archive](archive.md#file_copy-pull-incident-2026-11-05)).
2. The zip path has no second try after a dropped connection: the host fails. Add one
   if a lab shows it.
