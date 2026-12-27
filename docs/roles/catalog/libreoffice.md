# libreoffice — LibreOffice

Installs LibreOffice from the TDF x64 MSI: Still branch (the one TDF recommends for
institutions) by default, Fresh on request.

## Actions

| Action | Does |
|---|---|
| `<action>-fresh` | any standard action on the Fresh branch (`libreoffice-on-fresh`, `libreoffice-info-fresh`) |
| `noupdate` | turns off LibreOffice's own update check and updater (machine policies, locked in Tools > Options) and disables the Maintenance Service; `on` runs it too |
| `data-rm` | force-closes `soffice.bin` and deletes `AppData\Roaming\LibreOffice` in every local profile (resets per-user settings) |
| `history-off` | locks LibreOffice's recent documents list at size 0 for every user (machine policy `Office.Common/History/PickListSize`, `Final`); Windows' Recent shortcuts and jump lists are still written |
| `history-on` | removes that policy (and the keys above it left empty) |
| `history-rm` | force-closes `soffice.bin`, then in every local profile removes the record of opened documents (below); the rest of the profile and other programs' recent items stay |

## Variables

| Variable | Default | Purpose |
|---|---|---|
| `win_workman_libreoffice_jumplist_ids` | the seven modules' ids | jump lists `history-rm` deletes (see below) |

`history-rm` honours `win_workman_profiles_include` / `win_workman_profiles_exclude`
(see `pkg_utils` `profiles`).

## Where LibreOffice records opened documents

All per user, under `AppData\Roaming`:

| What | Where | `history-rm` |
|---|---|---|
| File > Recent Documents and the Start Center, with thumbnails | `LibreOffice\4\user\registrymodifications.xcu`, items under `Histories:HistoryInfo['PickList']` (`ItemList`, `OrderList`) | removes those lines |
| Document recovery offered at the next start (by name) | same file, `Office.Recovery/RecoveryList` entries with `oor:op="replace"` | removes those lines |
| Recovery copies and backup copies of saved documents | `LibreOffice\4\user\backup\` | empties it |
| Windows recent items | `Microsoft\Windows\Recent\*.lnk` | removes those pointing to a PickList document or to the folder holding one |
| Recent list of the taskbar icons | `Recent\AutomaticDestinations\<id>.automaticDestinations-ms` | deletes the ids in `win_workman_libreoffice_jumplist_ids` |

## Notes

- Versions and checksums of both branches are in `vars/main.yaml`, keyed `still` /
  `fresh`. TDF publishes only a detached GPG signature: the pinned sha256 are those of
  MSIs whose `.asc` verifies against the LibreOffice Build Team key (fingerprint in
  `vars/main.yaml`).
- `searchName` matches any release (`LibreOffice [0-9]*.[0-9]*.[0-9]*.[0-9]*`): every
  LibreOffice MSI shares one UpgradeCode, so a new version replaces the installed one
  and `on` must see it to upgrade. Four dotted numbers keep out the help packs.
  Still and Fresh therefore cannot be installed side by side.
- The Online Update feature installs the *LibreOffice Maintenance Service*
  (`update_service.exe`), which the MSI never removes (its `uninstall_updateservice`
  action cannot run under `REMOVE=ALL`). `off` deletes the service and its
  `HKLM\SOFTWARE\LibreOffice\MaintenanceService` key (the parent too if empty), and
  `cleanup_paths` removes `%ProgramFiles%\LibreOffice`. The feature is not left out
  at install time: with `REMOVE=gm_o_Onlineupdate` the MSI installs nothing on a new
  product (unnamed features keep their absent state), and `ADDLOCAL=ALL` would add
  every optional feature.
- LibreOffice is updated by `on`, so its own updates are turned off. Two mechanisms
  check for them: the `UpdateCheck` job (notice, optional download) and the MAR
  updater (`org.openoffice.Office.Update/Update/Enabled`), whose `updater.exe` asks a
  standard user for an administrator's credentials. `noupdate` writes `false` with
  `Final=1` for `Update/Enabled`, `AutoCheckEnabled` and `AutoDownloadEnabled` under
  `HKLM\SOFTWARE\Policies\LibreOffice` (LibreOffice's Windows registry layer, the
  same as its ADMX templates): every user, profiles created later included, and the
  options are greyed out with a padlock. It also disables the Maintenance Service
  (an MSI upgrade or repair sets it back to Manual). `on` applies it after every run,
  installed or not; `win_workman_libreoffice_noupdate: false` leaves both alone.
  `off` removes exactly those policy keys (and the keys above them left empty).
  The *Check now* button in Online Update stays active.
- Tested 2026-11-25 on a Windows test VM: `on` upgraded Still in place, `off` left no
  service, registry key, directory, shortcut or uninstall entry; Fresh was upgraded
  and removed in an earlier run.
- `history-rm`: LibreOffice writes `registrymodifications.xcu` back when it closes,
  and adds a document to the PickList and the recovery list as soon as it opens it:
  the action closes it by force first (users lose unsaved work), which leaves the
  open documents in the recovery list; it removes those too, so the next start shows
  no recovery dialog. `oor:op="remove"` recovery lines, which LibreOffice leaves after
  a clean close and which hold no name, stay: a second run reports no change.
  `registrymodifications.xcu` is rewritten only if what is left parses as XML.
- `history-off` blocks only LibreOffice's own list: File > Recent Documents and the
  Start Center stay empty (no PickList line in `registrymodifications.xcu`, also after
  a clean close), but LibreOffice still calls `SHAddToRecentDocs` on close, so the
  Recent shortcuts, the jump lists and `HKCU\...\Explorer\RecentDocs` keep growing.
  No LibreOffice setting turns that off; [`recent_items-off`](../management/recent_items.md)
  does, for every program. With the policy on, `history-rm` finds no document paths in the
  PickList, so it deletes the jump lists but not the Recent shortcuts.
  `off` (uninstall) removes the policy with the `noupdate` ones.
- The jump list ids come from LibreOffice's AppUserModelIDs
  (`TheDocumentFoundation.LibreOffice.<Writer|Calc|Impress|Draw|Math|Base|Startcenter>`):
  Windows hashes them (CRC-64 of the upper-case UTF-16 id), so they do not depend on
  the install path.
- Not touched by `history-rm`: Explorer's own recent files (Quick Access jump list,
  `HKCU\...\Explorer\RecentDocs`) and the native file dialog's MRU
  (`HKCU\...\ComDlg32`), shared with every program. A profile whose AppData is
  redirected is not covered.
- `history-rm` tested 2026-12-18 on a Windows test VM (Still 26.2.7): a `.txt` in
  Writer and a `.csv` in Calc, removed with LibreOffice closed and with both open (no
  recovery dialog and an empty Start Center at the next start, settings kept),
  `backup\` emptied, second run unchanged. `history-off` tested the same day: the
  menu showed "no documents" with a `.txt` and a `.csv` open and nothing was
  recorded in the xcu after a clean close; `off`/`on` twice each, second run unchanged,
  the `noupdate` policies left alone.
- How to read the effective configuration on a host: [notes](notes/libreoffice.md).
- `noupdate` tested 2026-12-18 on a Windows test VM (Still 26.2.7): settings read
  `false` through the configuration API with the policies and `true` without, the
  three options greyed out with a padlock, `on` over an installed and a new product,
  second run unchanged, `off` left no policy key.
