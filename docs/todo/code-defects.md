# Code defects found by the documentation audit

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md).

**Status:** found 2026-11-28 by reading the code; none reproduced on a host. Re-checked
2026-12-15: every line below still holds; fixed since and removed: googledrive
`defaults/maint.yaml` (`e65b809`), python310 "imminent" warning (`e65b809`),
`edge-on-32bit` paths (`b8b1883`), seb killing `seb` (`kill_processes`, `d65b46c`). The
`autocadlt2026-off` language pin moved to [autocad](autocad.md) (on hold). Role pages
already describe the current behaviour. Fix one, test it, delete its line.

## P2: wrong result with no error

- **`display_scale-set-100` may not give 100 %.** `roles/display_scale/vars/main.yaml:51`
  writes `Win8DpiScaling=0` for 100, which means "recommended": on a panel recommending
  more than 100 % the scale stays above it.
- **`vcredist14-off` can remove the 2012/2013 runtimes.** `searchName`
  `Microsoft Visual C++*Redistributable (x64)*` also matches the 2012 and 2013 x64
  entries; on a host without v14 they are what `off` finds.
- **`firefox`: the detected language overrides `win_workman_default_lang` from the
  inventory** (`roles/firefox/tasks/main.yaml:2`, `detect_lang` sets it whenever the
  locale matches); only a task token or `-e` forces it.
- **`seb-config_key` probably prints a wrong key.** `plugins/modules/seb_config.py:165`
  hashes the gzipped file; SEB derives the Config Key from the settings. Check against
  SEB's source before relying on it.

## P3: upgrades that never happen, small faults

- **`nircmd` never upgrades a host**: unversioned URL, no checksum, so the portable
  marker (filename and URL) never changes.
- **`brave` and `googledrive` run their installer at every `on`**: no version and no
  `version_file` (chrome and edge have one).
- **`laragon`: `searchName` contains the version** (`vars/main.yaml:17`): an older
  Laragon reads as absent and `off` leaves it.
- **`wol` waits on port 22 unless `ansible_port` is set** (`tasks/act_on.yaml:22`),
  also on WinRM hosts; `shutdown` gets it right.
- **`appx` provider reaches `win_package`** (latent): `pkg_utils/info.yaml` takes the
  provider from `detect_sw`, and `pkg_act_off.yaml:294` passes it to `win_package`,
  which has no `appx`. Unreachable today: `info.yaml` never sets `search_appx`.
- **`pkg_utils/shortcuts.yaml:7,9`**: `icon` and `directory` have no default, so an
  entry without them fails (documented as required in `pkg_utils.md`).
- **`googledrive-off` leaves the `AutoStartOnLogin` value.**
- **`sketchup2026`**: the `vcredist14` dependency guard lacks the `nodep` test
  (`tasks/main.yaml:13-18`; compare `googledrive/tasks/main.yaml:10`).
- **`winfsp` installs the VirtIO guest tools** (`virtiogt`) as a dependency, also on a
  physical PC.
- **Stale text**: `python313` has no warning though 3.13 gets no more Windows
  installers; header of `roles/ntop/vars/main.yaml` says "Postman";
  `pkg_utils/tasks/user_sessions.yaml:3` says "Unlike logoff", but `logoff.yaml` now
  counts every state too; `roles/winrar/meta/main.yaml` has another licence (MIT) and
  author, and it, `putty`, `winscp`, `notepadpp` and `powertoys` lack the `pkg_utils`
  dependency and `allow_duplicates` of the other roles (60 `false`, 32 `true`).
- **`googledrive`: `win_workman_googledrive_desktop_shortcut: false` empties
  `shortcuts`** instead of setting `shortcuts_create: false`, so `off` no longer removes
  a shortcut an earlier run created.
- **`brave` has no `kill_processes`**: a running Brave is not closed before uninstall.
- **`opera-off` may report success with Opera still installed**: without
  `installer.exe` the uninstall script returns `ran = false`; what follows is unchecked.
- **`services[]` `start_mode` and `state` have no default** in `pkg_act_on`: a schema
  without them fails (documented as required in `pkg_utils.md`).

## P3: manifests and comments out of step (docs audit, 2026-12-15)

Role pages already describe the code; these are in `meta/mcp.yaml` (what MCP and the
Fleet skill show; run `tools/fleet_skills.py` after) or in code comments.

- `veyon`: `win_workman_veyon_cli_path` listed in `meta/mcp.yaml` but not defined in
  `defaults/main.yaml` (works only through `default('', true)`).
- Missing in `meta/mcp.yaml`: `gcpw-off` removes `HKLM\SOFTWARE\Google\GCPW` only when
  GCPW was installed; `winfsp-off` stops `VirtioFsSvc`; `mysql_workbench` and
  `sketchup2026` install `vcredist14` first; `autocadlt2023`/`2026` give `<lang>` and
  `off-full` only in `notes`. `redpanda_cpp` notes carry a GCC version that goes stale.
- `autologon`, `win_iso`, `openssh` manifests show `{{ ansible_user }}`-style defaults
  without the `| default('')` of the real defaults.
- `win_workman_action: ""` in `defaults/main.yaml` of display_scale, file_copy,
  ps_policy, visual_effects, w32time, wallpaper: the dispatcher's own variable.
- Stale comments: header of `pkg_utils/tasks/include_tasks.yaml` (hooks in
  `defaults/main.yml`, `.yml` files; really `vars:` of the include and `.yaml`);
  commented `win_workman_firefox_default_lang` in `firefox/defaults`; "Coogle" in
  `gcpw/tasks/main.yaml`. `galaxy.yml` tags `winget` and `chocolatey`, used nowhere.
