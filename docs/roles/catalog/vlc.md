# vlc — VLC media player

Installs VLC from the upstream NSIS installer (`/S`); clears and turns off the
per-user history of opened media, or resets all of VLC's per-user data.

## Actions

| Action | Does |
|---|---|
| `history-rm` | force-closes `vlc.exe`, then in every local profile removes VLC's record of opened media (below); other programs' recent items and the rest of VLC's settings stay |
| `history-off` | sets `qt-recentplay=0` in `AppData\Roaming\vlc\vlcrc` of every local profile (and the Default one): VLC stops recording and clears its own list at the next start |
| `data-rm` | force-closes `vlc.exe`, then in every local profile deletes `AppData\Roaming\vlc` (preferences, media library `ml.xspf`, album art, recent media) and what `history-rm` removes outside it |
| `history-on` | sets `qt-recentplay=1` where a `vlcrc` exists (VLC's default when there is none) |

`history-off` does not touch what is already recorded outside VLC's list: run
`vlc-history-off,vlc-history-rm` to turn it off and clear it in one go.
[`recent_items-off`](../management/recent_items.md) stops the Windows recent items of
every program.

## Variables

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_vlc_jumplist_ids` | `[faef7def55a1d4b]` | jump lists `history-rm` and `data-rm` delete (see below) |
| `win_workman_vlc_history_include_default` | `true` | `history-on/off` also write the Default profile, for users who have not logged on yet |

`history-rm`, `history-on/off` and `data-rm` honour `win_workman_profiles_include` /
`win_workman_profiles_exclude` (see `pkg_utils` `profiles`).

## Where VLC records opened media

All per user, under `AppData\Roaming`:

| What | Where | `history-rm` |
|---|---|---|
| Media > Open Recent Media (30 entries) and resume positions | `vlc\vlc-qt-interface.ini`, `[RecentsMRL]` `list` / `times` | removes the section |
| Last folder of the file dialog | same file, `[General] filedialog-path` | removes the key |
| URL history of the Network tab | same file, `[OpenDialog] netMRL` | removes the key |
| File dialog state (folder history) | same file, `file-dialog-state` | removes the key |
| Windows recent items | `Microsoft\Windows\Recent\*.lnk`, added by VLC through `SHAddToRecentDocs` | removes those pointing to a file or folder of the VLC list, or to the folder holding one |
| Recent list of VLC's taskbar icon | `Recent\AutomaticDestinations\<id>.automaticDestinations-ms` | deletes the ids in `win_workman_vlc_jumplist_ids` |

## Notes

- `off` runs the registered uninstaller directly (`uninstall_via_helper`).
- The sha256 is the videolan.org sidecar, checked against the mirror download.
- A running VLC writes its in-memory list back to `vlc-qt-interface.ini` when it
  closes, undoing a cleanup: `history-rm` closes it by force first (a forced close
  skips that write), so users lose the media they were playing.
- VLC reads options only from the user's `vlcrc` (or its command line): there is no
  machine-wide setting, hence the per-profile write. A running VLC applies
  `history-on/off` at its next start; users can turn the option back on in
  Preferences > Interface.
- VLC sets no AppUserModelID: Windows derives the jump list id from the path of
  `vlc.exe`. `faef7def55a1d4b` is the one of `%ProgramFiles%\VideoLAN\VLC\vlc.exe`
  (64-bit install, the role's); a VLC elsewhere needs its id added.
- `data-rm` keeps one setting: where `qt-recentplay=0` was in `vlcrc` (`history-off`, or
  the user's choice) it leaves a `vlcrc` with that line alone, since without it VLC
  records again. The Default profile is not touched.
- Not touched: Explorer's own recent files (Quick Access jump list) and
  `HKCU\...\Explorer\RecentDocs`, shared with every program; by `history-rm` alone, also
  `ml.xspf` (the media library, only what users added to it) and the album art cache
  `vlc\art`. A profile whose AppData is redirected is not covered.
- A key left empty or `@Invalid()` (what VLC writes with `qt-recentplay` off) is
  left in place, so a second `history-rm` reports no change.
- Test: `tests/vlc_history.yaml` of the lab project (two profiles, seeded records that
  must survive, idempotence, Default profile, `data-rm`); passed 2026-12-27 on a Windows
  test VM. By hand with VLC itself: a recent list with a space, a comma and an accented
  name was removed with VLC running, and after `history-off` a played file left no
  trace on exit (2026-12-11); `data-rm` with VLC playing closed it and its folder did
  not come back (2026-12-27). An in-place upgrade leaves a single uninstall entry
  (2026-11-17).
