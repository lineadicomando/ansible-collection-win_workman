# Package workflow

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md).

## Wait mode for the helper uninstall in `pkg_act_off`

**Priority:** P3 — do it when a hang is actually observed; the current default is right  
**Status:** proposed; role list and line numbers re-checked 2026-12-15

`Start-Process -Wait` waits on the job object, every descendant included: needed by
bootstrapper-style programs, and a hang when one leaves a stray helper running.
`pkg_utils/tasks/start_process.yaml` already offers `win_workman_exec_wait_tree: false`
(process alone, optional `win_workman_exec_timeout`), but the helper uninstall in
`pkg_act_off.yaml` hardcodes `-Wait` (lines 340 and 342).

Fifteen roles set `uninstall_via_helper: true`: brave, dbeaver, driver_reviver,
embarcadero_devcpp, filezilla, firefox, goldendict, orwell_devcpp, powertoys, puredata,
redpanda_cpp, veyon, vivaldi, vlc, winrar; `audacity/tasks/remove_superseded.yaml` also
sets it to run the old release's Inno uninstaller. For most, the job-object
wait is load-bearing: NSIS uninstallers copy themselves to `%TEMP%` and the launched
process exits at once (`b1ce531`, the Dev-C++ roles). So: add the option with the
job-object wait as default, and switch it off per role only where a hang is observed.

## veyon `config`: a crashing `veyon-cli` export reads as a missing key

**Priority:** P3 — 4.10.x only; matters while a lab still runs it  
**Status:** found 2026-09-28; not reproduced on 4.11.2 and 4.11.3; code unchanged
(checked 2026-12-15)

`roles/veyon/tasks/import_keys.yaml:46` decides a key is installed when
`$LASTEXITCODE -eq 0` and the exported file exists. On 4.10.0 the export succeeds then
crashes on exit (`0xC0000005`), so the key reads as missing and the import fails with
"one or more key files already exist". Drop the exit-code test, keep the file (plus
the fingerprint). Fix only if a 4.10.x lab needs `config` before being upgraded.

## `version_file`: a program found only that way cannot be removed

**Priority:** P3 — chrome and edge only; the skip message tells the operator  
**Status:** known limitation of `d5aa649` (2026-10-20), no fix designed

`package.version_file` lets `pkg_act_on` skip an MSI when the executable on disk is at
the MSI version or newer (Google Updater can move Chrome past the enterprise MSI and
leave no uninstall entry). Detection reads uninstall entries only, so `off` cannot
remove such a program. To decide when it matters: `off` falls back on the vendor's
uninstaller next to `version_file` (Chrome's `setup.exe --uninstall --system-level`),
or `info` reports the program as present but unmanaged.
