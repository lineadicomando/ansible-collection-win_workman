# Code defects found by the documentation audit

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md).

**Status:** found 2026-11-28 by reading the code; none reproduced on a host. Re-checked
2026-12-16 at v0.30.0: every line below still holds; fixed since and removed:
`opera-off` reporting success with Opera still installed (`off` fails now when the
package is still detected, `8c917e1`; not run on opera), the `autologon` manifest
default (`683c2e6`), googledrive `defaults/maint.yaml` (`e65b809`), python310 "imminent"
warning (`e65b809`), `edge-on-32bit` paths (`b8b1883`), seb killing `seb`
(`kill_processes`, `d65b46c`), `display_scale-set-100` (2026-12-16: `Win8DpiScaling=1`,
tested on a VM recommending 125 %), `vcredist14-off` removing 2012/2013 (`version_like:
"14.*"`, tested on a VM with only 2013 x64), the detected language overriding
`win_workman_default_lang` (`detect_lang` writes `win_workman_detected_lang`; tested
with an inventory value on a VM), `seb-config_key` (SEB-JSON hash, checked against the
Moodle `quizaccess_seb` test vectors). The `autocadlt2026-off` language pin moved to
[autocad](autocad.md) (on hold). Role pages already describe the current behaviour. Fix
one, test it, delete its line.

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
