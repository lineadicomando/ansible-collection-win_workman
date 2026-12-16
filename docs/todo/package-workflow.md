# Package workflow

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md).

## Wait mode for the helper uninstall in `pkg_act_off`

**Priority:** P3 — do it when a hang is actually observed; the current default is right  
**Status:** proposed; role list and line numbers re-checked 2026-12-16

`Start-Process -Wait` waits on the job object, every descendant included: needed by
bootstrapper-style programs, and a hang when one leaves a stray helper running.
`pkg_utils/tasks/start_process.yaml` already offers `win_workman_exec_wait_tree: false`
(process alone, optional `win_workman_exec_timeout`), but the helper uninstall in
`pkg_act_off.yaml` hardcodes `-Wait` (lines 347 and 349).

Fifteen roles set `uninstall_via_helper: true`: brave, dbeaver, driver_reviver,
embarcadero_devcpp, filezilla, firefox, goldendict, orwell_devcpp, powertoys, puredata,
redpanda_cpp, veyon, vivaldi, vlc, winrar; `audacity/tasks/remove_superseded.yaml` also
sets it to run the old release's Inno uninstaller. For most, the job-object
wait is load-bearing: NSIS uninstallers copy themselves to `%TEMP%` and the launched
process exits at once (`b1ce531`, the Dev-C++ roles). So: add the option with the
job-object wait as default, and switch it off per role only where a hang is observed.

## `version_file`: a program found only that way cannot be removed

**Priority:** P3 — chrome and edge only; the skip message tells the operator  
**Status:** known limitation of `d5aa649` (2026-10-20), no fix designed; unchanged by the
`off` verify of `8c917e1`, which reads uninstall entries too (checked 2026-12-16)

`package.version_file` lets `pkg_act_on` skip an MSI when the executable on disk is at
the MSI version or newer (Google Updater can move Chrome past the enterprise MSI and
leave no uninstall entry). Detection reads uninstall entries only, so `off` cannot
remove such a program. To decide when it matters: `off` falls back on the vendor's
uninstaller next to `version_file` (Chrome's `setup.exe --uninstall --system-level`),
or `info` reports the program as present but unmanaged.
