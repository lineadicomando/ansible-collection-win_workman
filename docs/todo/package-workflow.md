# Package workflow

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md).

## Wait mode for the helper uninstall in `pkg_act_off`

**Priority:** P3 — do it when a hang is actually observed; the current default is the right one  
**Status:** proposed — role list updated 2026-11-30

`Start-Process -Wait` does not simply `WaitForExit()` on the process it
launched: it waits for the whole job object, every descendant included. That is
what makes bootstrapper-style installers work, where the parent hands off to a
child and exits at once, and it is also what hangs forever when a program leaves
a stray helper running.

`tasks/start_process.yaml` exposes the choice: `win_workman_exec_wait_tree`
defaults to `true` (the job-object wait) and can be set to `false` to wait on
the launched process alone, with an optional `win_workman_exec_timeout`. The
helper uninstall inside `pkg_act_off` still hardcodes `-Wait`
(`pkg_act_off.yaml:309` and `:311`).

Fourteen roles declare `uninstall_via_helper: true`: dbeaver, driver_reviver,
embarcadero_devcpp, filezilla, firefox, goldendict, orwell_devcpp, powertoys, puredata,
redpanda_cpp, veyon, vivaldi, vlc, winrar. A fifteenth caller sits outside
the schema: `audacity/tasks/remove_superseded.yaml` sets it to run the old
release's Inno uninstaller. For most of them the job-object wait is
load-bearing: NSIS uninstallers copy themselves to `%TEMP%` and the launched
process exits immediately — `b1ce531` is exactly that failure on the Dev-C++
roles. A process-only wait would report a barely started uninstall as finished.

So: add the option with `true` as the default, then enable it per role only
where a hang is actually observed. Do not flip the default.

## veyon `config`: a crashing `veyon-cli` export reads as a missing key

**Priority:** P3 — 4.10.x only; matters while a lab still runs it  
**Status:** found 2026-09-28; not reproduced on 4.11.2 and 4.11.3

`tasks/import_keys.yaml` decides whether a key is installed from the exit code
of `veyon-cli authkeys export`. On 4.10.0 the export succeeds and then crashes
on exit (`0xC0000005`), so the key reads as missing, the import runs again and
fails with "one or more key files already exist". Base the check on the
exported file (`Test-Path` plus the fingerprint) rather than on `$LASTEXITCODE`.
On `teacher` (2026-09-28) `config` imported the key on a fresh 4.11.2 and found it
unchanged after the upgrade to 4.11.3, so the export exits cleanly there. Fix it
only if a 4.10.x lab needs `config` before being upgraded.

## `version_file`: a program found only that way cannot be removed

**Priority:** P3 — chrome and edge only; the skip message already tells the operator  
**Status:** known limitation of `d5aa649` (2026-10-20), no fix designed

`package.version_file` lets `pkg_act_on` skip an MSI when the executable on disk
is already at the MSI version or newer: Google Updater can move Chrome past the
enterprise MSI and leave it with no uninstall entry. Detection still reads the
uninstall entries only, so such a program is "not installed" for `off`, which
cannot remove it; the skip message says so. Chrome sets `version_file` to
`chrome.exe`; Edge opted in with `5912f96`.

To decide when it matters: either have `off` fall back on the vendor's own
uninstaller next to `version_file` (Chrome's `setup.exe --uninstall
--system-level`), or report the program as present-but-unmanaged in `info` so
the gap is visible before anyone relies on `off`.

## Remote tmp ACL: exercise the `win_iso` path, not run yet

**Priority:** P2 — merged in `22ec497`, one consumer not run since  
**Status:** `wu` path done 2026-12-15; `win_iso` not run

`pkg_utils/tasks/remote_tmp.yaml`, run by the dispatcher, gives
`win_workman_remote_tmp` (and `ansible_remote_tmp`) SYSTEM and Administrators full
control, no inheritance; Ansible creates the directory readable by the connecting user
alone. Tested on VMs: become to SYSTEM fails with the old ACL and works after, a SYSTEM
scheduled task runs a staged script, `openssh-update` reads its MSI from there, and
(2026-12-15) `wu-run-optional-updates` installed a preview cumulative as SYSTEM through
`run_optional.yaml`, with no `ansible_remote_tmp` override.

Left: a `win_iso` build, whose `setup.ps1.j2` now creates the directory with that ACL
during Setup (template rendering checked only). Build one, install a VM from it, then
check the ACL of the directory and run a become task before any other run touches it.
