# `file_copy-pull` on large directories

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md).

## `file_copy-pull`: no second try on the zip path

**Priority:** P3 — wait for a lab to show it  
**Status:** 2026-12-27: output size closed, see the
[incident](archive.md#file_copy-pull-incident-2026-11-05). A directory of more than
`win_workman_file_copy_pull_archive_above` (20) files without `archive` goes through one
zip (v0.40.0).

A connection dropped while the zip is made or fetched fails the host; the one-by-one
path waits for the host and tries again. Add the same second try to `pull_archive.yaml`
if a lab shows it.
