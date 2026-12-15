# `file_copy-pull` on large directories

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md).

## `file_copy-pull`: large directories lose files and flood the output

**Priority:** P2 — on a large folder it silently drops files and can bring down the MCP
client  
**Status:** found 2026-11-05 on a production host; `tasks/act_pull.yaml` unchanged
since `03660be` (checked 2026-12-15), fix not written

A pull of 1702 files (three directories of ~570 files, 36 MB, no `archive`) through
`run_tasks` lost 40 consecutive files while the host stopped answering over SSH, yet
ended `unreachable=1`, `failed=0`, `"All items completed"`, and *Report what was
pulled* never ran. The run log was ~380 MB on one line: each item of `Fetch the files`
(`loop: … | subelements('Files')`) carries `item.0`, the whole target with its `Files`
list, so the output grows with the square of the files per directory; the MCP client
dropped its connection while the run went on. Details:
[archive](archive.md#file_copy-pull-incident-2026-11-05).

### What to change

1. Loop over a flat list of `{Index, Profile, Path, Rel}` built once (`subelements`
   then a `map` that drops `Files`), so no item embeds the listing.
2. Retry a fetch on a transient SSH error (`retries`/`until`, or `ignore_unreachable`
   and a summary), and make the report list the files that did not arrive, per item,
   failing the host on a non-zero count.
3. Consider switching to the archive path above a file-count threshold (one zip, one
   `fetch`); `roles/file_copy/meta/mcp.yaml` already recommends `archive` for many
   small files.
4. MCP server: the summary returned by `run_tasks` should stay small whatever the play
   prints; check why the client dropped on a 380 MB log.

### How to test on a test VM

1. A directory of ~600 small files in three subfolders (a PowerShell loop), three such
   items: `run_tasks(["file_copy-pull"], extra_vars={"win_workman_file_copy_items":
   [{"src": "C:\\Temp\\pulltest", "dest": "pulltest"}, …]})`. Before the fix the log
   grows with the square of the files per item.
2. While the loop runs, block port 22 for a minute (`New-NetFirewallRule -Direction
   Inbound -LocalPort 22 -Protocol TCP -Action Block`, then remove it) or `virsh
   suspend`/`resume`. Before the fix: `unreachable=1`, `failed=0`, no report, missing
   files.
3. After the fix: a list of the missing files (or none, after retries) and a log of a
   few MB at most.
