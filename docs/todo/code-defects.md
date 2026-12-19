# Code defects found by the documentation audit

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md).

**Status:** found 2026-11-28 by reading the code, none reproduced on a host; re-checked
2026-12-19. Role pages describe the current behaviour. Fix one, test it, delete its
line; fixed ones: [archive](archive.md#code-defects-fixed).

## P3: upgrades that never happen, small faults

- **`brave` and `googledrive` run their installer at every `on`**: no version and no
  `version_file` (chrome and edge have one).
- **`laragon`: `searchName` contains the version** (`vars/main.yaml:17`): an older
  Laragon reads as absent and `off` leaves it.
- **`appx` provider reaches `win_package`** (latent): `pkg_utils/info.yaml` takes the
  provider from `detect_sw`, and `pkg_act_off.yaml:301` passes it to `win_package`,
  which has no `appx`. Unreachable today: `info.yaml` never sets `search_appx`.
- **`pkg_utils/shortcuts.yaml:7,9`**: `icon` and `directory` have no default, so an
  entry without them fails (documented as required in `pkg_utils.md`).
- **`googledrive-off` leaves the `AutoStartOnLogin` value.**
- **`winfsp` installs the VirtIO guest tools** (`virtiogt`) as a dependency by default,
  also on a physical PC (`winfsp-on-nodep` avoids it, `f785caa`): decide whether that
  is enough or the dependency should follow the hardware.
- **Stale text**: `python313` has no warning though 3.13 gets no more Windows
  installers; header of `roles/ntop/vars/main.yaml` says "Postman";
  `roles/winrar/meta/main.yaml` has another licence (MIT) and
  author, and it, `putty`, `winscp`, `notepadpp` and `powertoys` lack the `pkg_utils`
  dependency and `allow_duplicates` of the other roles (60 `false`, 32 `true`).
- **`googledrive`: `win_workman_googledrive_desktop_shortcut: false` empties
  `shortcuts`** instead of setting `shortcuts_create: false`, so `off` no longer removes
  a shortcut an earlier run created.
- **`brave` has no `kill_processes`**: a running Brave is not closed before uninstall.
- **`services[]` `start_mode` and `state` have no default** in `pkg_act_on`: a schema
  without them fails (documented as required in `pkg_utils.md`).
