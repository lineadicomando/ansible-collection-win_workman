# optimize — Disk optimisation

Runs `Optimize-Volume` (the PowerShell `defrag /O`) on each listed drive and prints
what it reports, unless Windows is already optimizing that drive. Windows picks the operation by media type: retrim on SSDs, analysis
and defragmentation on HDDs, which can take long. There is no `off`.

## Actions

| Action | Does |
|---|---|
| `on` (default) | Optimise every drive in `win_workman_optimize_volumes` |

## Variables

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_optimize_volumes` | `["C"]` | Drive letters, no colon |
| `win_workman_optimize_defrag` | `false` | Pass `-Defrag`: defragment whatever the media type, SSDs included (not recommended) |
| `win_workman_optimize_when_busy` | `skip` | A drive Windows is already optimizing: `skip`, `wait`, `fail` ([below](#a-drive-already-being-optimized)) |
| `win_workman_optimize_wait_timeout` | `1800` | Seconds `wait` waits |

## A drive already being optimized

Windows' automatic maintenance runs the scheduled task
`\Microsoft\Windows\Defrag\ScheduledDefrag` (`defrag.exe -c -h -o -$`) when a PC is idle,
and `Optimize-Volume` then fails: "Another volume optimization operation is currently in
progress on the volume" (StorageWMI 43024), or a bare "Failed". Seen in labs on up to 8
PCs of 30 in a maintenance round, which leaves them idle for chkdsk, wim-scan and sfc;
the task lasted 20–27 minutes on NVMe SSDs.

Before each drive the role reads, without changing anything: `ScheduledDefrag` in the
state Running (since its last run time), and any `defrag.exe` process with `-c` (all
volumes) or the drive in its command line. `Optimize-Volume` goes through `defragsvc`
and starts no `defrag.exe`, so a process is never the role's own. Defrag events are not
read (localised text). Then, by `win_workman_optimize_when_busy`:

- `skip` (default): no `Optimize-Volume` on that drive, neither failed nor changed:
  `C: skipped | skipped before the start: another optimization is already running
  (ScheduledDefrag since 08:33, defrag.exe PID 1234 since 08:33 (defrag -c -h -o -$))`.
  Windows is doing the same work; waiting would hold a whole lab's step for its
  slowest PC.
- `wait`: check every 30 s up to `win_workman_optimize_wait_timeout`, then optimize; a
  drive still busy is skipped (`skipped after the wait`).
- `fail`: the host fails with the same reason.

When `Optimize-Volume` fails all the same (Windows started right after the check), the
signals are read again: busy, the failure is handled as above, with the error kept in
the output; otherwise the host fails with the message and its StorageWMI code. Every
drive is tried and shown before the host fails. Nothing stops or disables
`ScheduledDefrag`.

Fact `win_workman_optimize_report`, one entry per drive: `drive`, `action` (`optimized`,
`skipped`, `failed`), `busy`, `reasons`, `since`, `error`. The workflows of
ansible-win_edulab pass it on (`wf_optimize`) and list the skipped drives in their
report.

## Notes

- `Optimize-Volume` reports only on the verbose stream, with hundreds of progress
  lines (`<step>:  33% ...`): the task captures the stream and drops them.
- Reports `changed` when a drive was optimized.
- Planned, not built: an `analyze` action (`Optimize-Volume -Analyze`) that reports
  fragmentation without defragmenting HDDs, see
  [management](../../todo/management.md).
