# VLC role

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md).

## `vlc-rm-data`: remove all of VLC's per-user data

**Priority:** P3 — improvement, on request  
**Status:** proposed 2026-12-11; `act_rm.yaml` accepts only `history` (checked 2026-12-15)

`vlc-rm-history` removes only the record of opened media. A full reset, as
`libreoffice-rm_data` and `chrome-rm-profile` do, would delete `AppData\Roaming\vlc`
(vlcrc, vlc-qt-interface.ini, `ml.xspf`, the album art cache `art\`) in every profile
after a forced close, plus what `rm-history` removes outside it (Recent shortcuts,
jump list). Add it as a second target of the `rm` action (`act_rm.yaml` already
validates the argument), reusing the Recent and jump list part of `rm_history.yaml`.
Mind `vlc-history-off`: deleting vlcrc turns recording back on, so `rm-data` has to
rewrite `qt-recentplay=0` where it was set, or say that it does not.
