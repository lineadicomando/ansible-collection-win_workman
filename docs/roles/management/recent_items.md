# recent_items — Windows recent items

Turns off, for every program and every user, the record Windows keeps of the documents
opened: the *Recent* folder, the jump lists of the taskbar, the recent files of
Explorer's Home, `HKCU\...\Explorer\RecentDocs`. For shared lab PCs, where the next
student would see what the previous one opened.

## Actions

| Action | Does |
|---|---|
| `info` (default) | Report the two policies; read-only |
| `off` | Stop the recording and empty what is recorded, for each user from their next logon |
| `on` | Remove both policies: Windows' default behaviour |

## Variables

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_recent_items_clear_on_exit` | `true` | `false`: `off` leaves what is already recorded on disk, hidden; it shows again after `on` |

## Notes

- Two values in `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer`,
  which Windows also reads for 32-bit programs and for users created later:

  | Value | Written by | Effect |
  |---|---|---|
  | `NoRecentDocsHistory` | `off` | `SHAddToRecentDocs`, the call programs and Explorer use, records nothing |
  | `ClearRecentDocsOnExit` | `off`, unless `clear_on_exit` is `false` | `Recent\*.lnk` and `RecentDocs` are emptied |

- A process reads the policies when it starts. Programs started after `off` record
  nothing; the Explorer of a user already logged on goes on recording what they open
  from it, still shows the recent files, and empties nothing at that logoff. The role
  forces no logoff: run `recent_items-off,logoff` to have it at once.
- Seen on Windows 11 25H2 from the next logon: the records emptied, the *Recent* tab
  gone from Explorer's Home, no trace of a document opened with a double click.
- The jump list files (`Recent\AutomaticDestinations`) are not rewritten: the names of
  documents opened before `off` can still be read in them, though nothing shows them.
  `libreoffice-history-rm` and `vlc-history-rm` delete those of the two programs.
- The folders pinned in Quick Access stay.
- Lists a program keeps by itself are not touched: Office, the browsers, the tabs
  Notepad opens again, the Open Recent menus of LibreOffice and VLC
  (`libreoffice-history-off` and `vlc-history-off` turn off those two).
- A domain GPO that sets the same policies wins at its next refresh.
- Test: `tests/recent_items.yaml` of the lab project, with an account logged on at the
  console: without a desktop session Windows records nothing, whatever the policy.
