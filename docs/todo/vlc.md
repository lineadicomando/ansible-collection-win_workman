# VLC role

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md).

## `vlc-data-rm`: remove all of VLC's per-user data

**Priority:** P3 — improvement, on request  
**Status:** proposed 2026-12-11; no `data` action (checked 2026-12-18)

`vlc-history-rm` removes only the record of opened media. A full reset, as
`libreoffice-data-rm` and `chrome-profile-rm` do, would delete `AppData\Roaming\vlc`
(vlcrc, vlc-qt-interface.ini, `ml.xspf`, the album art cache `art\`) in every profile
after a forced close, plus what `history-rm` removes outside it (Recent shortcuts,
jump list). Add it as a `data` action with the `rm` verb, as `libreoffice-data-rm`,
reusing the Recent and jump list part of `rm_history.yaml`.
Mind `vlc-history-off`: deleting vlcrc turns recording back on, so `data-rm` has to
rewrite `qt-recentplay=0` where it was set, or say that it does not.
