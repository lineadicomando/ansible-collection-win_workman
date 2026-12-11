# vlc — VLC media player

Installs VLC from the upstream NSIS installer (`/S`). Beyond the standard package
actions, it clears and turns off the per-user history of opened media.

## Actions

| Action | Does |
|---|---|
| `rm-history` | Force-closes `vlc.exe`, then in every local profile removes VLC's record of opened media (below). Other programs' recent items and the rest of VLC's settings are kept |
| `history-off` | Sets `qt-recentplay=0` in `AppData\Roaming\vlc\vlcrc` of every local profile and of the Default profile: VLC stops recording, and clears its own list at the next start |
| `history-on` | Sets `qt-recentplay=1` where a `vlcrc` exists (VLC's default when there is none) |

`history-off` does not touch what is already recorded outside VLC's list: run
`vlc-history-off,vlc-rm-history` to turn it off and clear it in one go.

## Variables

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_vlc_jumplist_ids` | `[faef7def55a1d4b]` | Jump lists `rm-history` deletes (see below) |
| `win_workman_vlc_history_include_default` | `true` | `history-on/off` also write the Default profile, for users who have not logged on yet |

`rm-history` and `history-on/off` honour `win_workman_profiles_include` /
`win_workman_profiles_exclude` (see `pkg_utils` `profiles`).

## Where VLC records opened media

All per user, under `AppData\Roaming`:

| What | Where | `rm-history` |
|---|---|---|
| Media > Open Recent Media (30 entries) and resume positions | `vlc\vlc-qt-interface.ini`, `[RecentsMRL]` `list` / `times` | removes the section |
| Last folder of the file dialog | same file, `[General] filedialog-path` | removes the key |
| URL history of the Network tab | same file, `[OpenDialog] netMRL` | removes the key |
| File dialog state (folder history) | same file, `file-dialog-state` | removes the key |
| Windows recent items | `Microsoft\Windows\Recent\*.lnk`, added by VLC through `SHAddToRecentDocs` | removes those pointing to a file or folder of the VLC list, or to the folder holding one |
| Recent list of VLC's taskbar icon | `Recent\AutomaticDestinations\<id>.automaticDestinations-ms` | deletes the ids in `win_workman_vlc_jumplist_ids` |

## Notes

- `off` runs the registered uninstaller directly (`uninstall_via_helper`), as for
  every NSIS installer in the collection.
- The sha256 is the videolan.org sidecar, checked against the mirror download.
- A running VLC writes its in-memory list back to `vlc-qt-interface.ini` when it
  closes, undoing a cleanup: `rm-history` closes it by force first (a forced close
  skips that write), so users lose the media they were playing.
- VLC reads options only from the user's `vlcrc` (or its command line): there is no
  machine-wide setting, hence the per-profile write. A running VLC applies
  `history-on/off` at its next start; users can turn the option back on in
  Preferences > Interface.
- VLC sets no AppUserModelID: Windows derives the jump list id from the path of
  `vlc.exe`. `faef7def55a1d4b` is the one of `%ProgramFiles%\VideoLAN\VLC\vlc.exe`
  (64-bit install, the role's); a VLC elsewhere needs its id added.
- Not touched: Explorer's own recent files (Quick Access jump list) and
  `HKCU\...\Explorer\RecentDocs`, shared with every program; `ml.xspf` (the media
  library, only what users added to it) and the album art cache `vlc\art`. A profile
  whose AppData is redirected is not covered.
- A key left empty or `@Invalid()` (what VLC writes with `qt-recentplay` off) is
  left in place, so a second `rm-history` reports no change.
- `rm-history` and `history-on/off` tested 2026-12-11 on a Windows test VM with
  3.0.24: `tests/vlc_history.yaml` of the lab project (two profiles, seeded records
  that must survive, idempotence, Default profile), then by hand with VLC itself: a
  recent list with a space, a comma and an accented name was removed with VLC
  running, and with `history-off` a played file left no trace on exit.
- Tested 2026-11-17 on a real host: upgrade from 3.0.23, `info` then reported 3.0.24
  with a single uninstall entry.
