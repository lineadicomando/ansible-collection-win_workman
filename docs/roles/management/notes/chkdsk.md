# chkdsk — field notes

Observations behind the design of [`chkdsk`](../system-tools.md#chkdsk) `fix` and
`cancel`; not needed to run the role. Tried on a Windows 11 25H2 test VM (Italian),
2026-12-18.

## Scheduling the repair

- `Repair-Volume -DriveLetter C -SpotFix` on the system volume returns `Failed` (with
  `-ErrorAction Stop`: "The repair failed") and still schedules the check:
  `BootExecute` gains `autocheck autochk /p \??\C:` before `autocheck autochk *`.
- `chkdsk C: /spotfix` and `chkdsk C: /f` write the same entry, after asking "schedule
  at the next restart? (S/N)". The letter is localised: on an Italian system a `Y` on
  stdin is refused and the question repeats until stdin ends (exit 3 either way).
- The entry is gone from `BootExecute` after the boot that ran it.
- `chkntfs /x C:` rewrites the whole value (`autocheck autochk /k:C *`), dropping the
  entries of every volume; `chkntfs /d` restores `autocheck autochk *`. `cancel` edits
  the value instead and removes only the entries of its volumes.

## What runs at boot

- With nothing recorded by `/scan` (a healthy volume), the scheduled check is a full one:
  "Correzione (C:) Fase 1…", stages 1–3; about 25 s on the VM's disk, first estimate 21
  minutes.
- With a corrupt MFT record (a broken update sequence on a test volume, written from the
  host), `chkdsk /scan` exited 7 (`ScanErrorsFoundNeedSpotFix`), dirty bit set, health
  `Warning`, finding "struttura file di base danneggiata … in coda per la riparazione
  offline". After `Repair-Volume -SpotFix` and a restart the console showed "Analisi e
  ripristino dell'unità (T:)": the spotfix, no stages. The volume came back clean, not
  dirty, `Healthy`; the file was readable with its data; `/scan` exited 0.
- A file renamed only in its MFT record (index and `$FILE_NAME` disagreeing) is fixed
  by `/scan` online (exit 5): no restart needed.
- Before both checks: "press any key within N seconds to cancel the check",
  `AutoChkTimeout` (8 on the VM). With `chkntfs /t:0` (the same value) the check starts
  at once, with no prompt.

## Reading the outcome after the boot

- The report is event 1001 of `Microsoft-Windows-Wininit` in Application, localised.
  `Get-WinEvent -FilterHashtable @{LogName='Application'; ProviderName=...}` refuses
  that provider ("the providers do not write to any of the logs"): filter by `Id`,
  then by `ProviderName` in the pipeline.
- After the spotfix, event 1001 held a full check that found nothing, not the spotfix:
  not a reliable record of the repair. `Microsoft-Windows-Ntfs` event 98 in System,
  per volume at each mount, says before it "must be taken offline briefly for a spot
  fix" and after it "is healthy". `fix-restart` relies on a new `/scan` instead.

## Reproducing a corrupt volume

The system volume of the test VMs is BitLocker-encrypted (protection suspended), so it
cannot be edited from the host, and a new volume gets encrypted at once
(`Disable-BitLocker` before editing it). A second qcow2 disk, NTFS, with the page file on
it so that it cannot be locked like C:; with the VM off, `qemu-nbd`, `ntfsinfo -F` for
the MFT record of a test file, then one byte flipped at the end of its second sector.
