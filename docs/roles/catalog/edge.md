# edge — Microsoft Edge

Microsoft Edge Enterprise MSI (`registry` provider), pinned with a checksum, 64-bit;
the task argument `32bit` selects the x86 MSI. The role installs and upgrades Edge
but never removes it. Adds a lockdown policy set and profile removal for every user.

## Actions

| Action | Does |
|---|---|
| `off` | Deliberate no-op that prints why: Windows components depend on Edge, and removing it, even with the enterprise uninstall string, left a lab machine unstable |
| `privacy-on` | Policies under `HKLM\SOFTWARE\Policies\Microsoft\Edge`: no sign-in, sync, first-run and import wizard, history saving, password manager, autofill, metrics; browsing data cleared on exit; extension blocklist `*` plus allow/force lists |
| `privacy-off` | Removes those values; a policy key is removed only when nothing else is left in it |
| `profile-rm` | Kills `msedge.exe`, deletes `AppData\Local\Microsoft\Edge` of every local profile, removes every desktop shortcut to `msedge.exe` |

## Variables

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_edge_shortcuts` | `false` | Public Desktop and Start Menu shortcuts; since `off` is a no-op, turning it back to `false` leaves them: delete them by hand |
| `win_workman_edge_shortcut_url` | `""` | URL appended to the shortcut arguments |
| `win_workman_edge_shortcut_no_first_run` | `true` | Add `--disable-search-engine-choice-screen --no-default-browser-check --no-first-run` |
| `win_workman_edge_extension_allowlist` | `[]` | IDs users may still install despite the blocklist |
| `win_workman_edge_extension_forcelist` | `[]` | Extensions installed for every user, not removable; `<id>;<update URL>` |

## Notes

- Edge looks a bare extension ID up in the Edge Add-ons store. A Chrome Web Store
  extension in the forcelist needs the Web Store update URL after its ID:
  `ghbmnnjooekpmoecnnnilnnbdlolhkhi;https://clients2.google.com/service/update2/crx`
  (Google Docs Offline). In the allowlist, the same extension also needs the user to
  turn on "Allow extensions from other stores" in `edge://extensions`.
- Unlike chrome, the blocklist is always set and cookies always cleared on exit.
- Edge installs under `%ProgramFiles(x86)%` whatever the MSI architecture; shortcuts
  and `version_file` follow that (mapping it like chrome pointed them at a path that
  does not exist).
- Edge updates itself past the pinned MSI: `version_file` is `msedge.exe`, so `on`
  skips an older MSI instead of reinstalling it
  ([pkg_utils](../core/pkg_utils.md#installer-version-check-no-version-version_file)).
