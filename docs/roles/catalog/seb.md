# seb — Safe Exam Browser

Safe Exam Browser 3.x MSI (`msi` provider), pinned with a checksum, 64-bit; the task
argument `32bit` selects the x86 MSI. `on` also installs `vcredist14` (`seb-on-nodep` skips it). The role
generates a machine-level `SebClientSettings.seb` from a dict and deploys it
separately from the install: `on` installs only, run `seb-on,seb-deploy` for both.

## Actions

| Action | Does |
|---|---|
| `deploy` | Builds the `.seb` from `win_workman_seb_client_settings` on the controller and copies it to `win_workman_seb_client_settings_dest`; does not install SEB |
| `undeploy` | Deletes the deployed `.seb`; SEB stays installed |
| `config_key` | Prints the SEB Config Key of the settings for Moodle (`run_once`); writes nothing to the hosts |

## Variables

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_seb_client_settings` | baseline lockdown, see `defaults/main.yaml` | Settings dict serialised as an XML plist into the `.seb`; an override replaces the whole dict, it is not merged |
| `win_workman_seb_client_settings_dest` | `C:\ProgramData\SafeExamBrowser\SebClientSettings.seb` | Path of the deployed file; its directory is created |
| `win_workman_seb_shortcuts` | `false` | Public Desktop shortcut; `off` removes it whatever the value |

The baseline: start page `safeexambrowser.org`, no quit, logging to
`C:\ProgramData\SafeExamBrowser\Logs`, fullscreen, pop-ups blocked, separate desktop
with Explorer killed, SEB service enforced (`sebServicePolicy: 2`), browser profile
removed at the end, keyboard hooks with Alt+Tab, Alt+F4, PrintScreen, Ctrl+Esc
blocked, Ctrl+Alt+Del screen limited to shutdown, clipboard blocked
(`clipboardPolicy: 1`), Browser Exam Key sent, URL filter allowing only
`safeexambrowser.org`.

## Notes

- `on` and `off` force-close `SafeExamBrowser`, `SafeExamBrowser.Client` and
  `SEBConfigTool` (`kill_processes`): an exam in progress is ended. `deploy` and
  `undeploy` close nothing.
- `allowVirtualMachine: true` in the baseline is for the test VMs: set it to `false`
  for real exams.
- `allowScreenSharing: true` is required with Veyon: without it SEB calls
  `SetWindowDisplayAffinity(WDA_EXCLUDEFROMCAPTURE)` and Veyon shows a black screen.
- `enableAltCtrl` and `insideSebEnableShutDown` stay `true` so technicians can use
  Ctrl+Alt+Del and shut down; Ctrl+Alt+Del itself cannot be intercepted (Windows SAS).
- `newBrowserWindowByLinkPolicy` (0 block, 1 same window, 2 new window) works on
  Windows, whatever the spec says (checked with SEB 3.10.3 on a test VM); `allowQuit` is "currently Mac only" in the spec but honoured on Windows.
  Windows-only keys: `logDirectoryWin`, `createNewDesktop`, `killExplorerShell`,
  `sebServicePolicy`, `removeBrowserProfile`, `hookKeys` and the `enable*` key
  switches (they need `hookKeys: true`), `insideSebEnable*`. Full list with defaults:
  skill `win-workman-seb-config` of the ansible-win_edulab project.
- The `.seb` is unencrypted: gzip of `plnd` + gzip of the plist, with `mtime=0`, so
  the same dict gives the same bytes and `deploy` reports `changed` only on a real
  change.
- `config_key` derives the key from the settings as SEB does (SHA-256 of the
  "SEB-JSON": no `originatorVersion`, keys sorted case-insensitively, empty
  dictionaries dropped; [SEB docs](https://safeexambrowser.org/developer/seb-config-key.html)),
  checked against the test vectors of Moodle's `quizaccess_seb`: it is the key Moodle
  extracts when the same `.seb` is uploaded (*Quiz → Safe Exam Browser → Require Safe
  Exam Browser*). Any settings change changes the key.
- `sendBrowserExamKey` adds `X-SafeExamBrowser-RequestHash` to every request; it is
  inert unless the LMS verifies it (Google Classroom does not).
