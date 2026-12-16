# wu — field notes

Observations behind the design of [`wu`](../wu.md); not needed to run the role.

## Failed rounds tried again

On a lab of 27 laptops whose pause had expired, 8 failed with `0x80240016` on the
cumulative (the Update Orchestrator was installing it, client `UpdateAgentLCU` in the
Setup log), and 4 with `0x8024401C` (all downloading at once on one Wi-Fi access point);
a second run with a restart, and with 6 hosts at a time, cleared all of them. Hence the
retry families and the advice to keep Wi-Fi runs to forks 5–8.

Reproduced on a test VM (2026-12-16, v0.30.0): a second WUA client running as SYSTEM
was installing the cumulative when `win_updates` made its install call. `win_updates`
reported the cumulative and the .NET update failed with code 0; System event 20 had
`0x80240016` for the first and `0x80240035` for the second, which
`files/update_errors.ps1` filled in. The round was classified busy, waited for
servicing to be idle (about 11 minutes), restarted and tried again; the report showed
"Windows was installing updates itself (0x80240035, 0x80240016), restarted", and the
cumulative, installed by the other client, as not offered again. From a fresh image
Windows usually gets there first instead: it stages the cumulative during the
download, and the round fails on the pending reboot with no code (same retry).

## Restart not left to `win_updates`

After a cumulative Windows rebooted again on its own (TrustedInstaller, twice in 13
minutes on a test VM) while `win_updates`, its own reboot over at the logon screen, was
already searching: the host dropped as unreachable and the report was lost.

## Optional updates

Seen in the labs as `OptionalInstallation`: the monthly non-security preview cumulative
("D week", `Updates`; Settings: `2026-09 Aggiornamento della versione di anteprima
(KB5124010) (26200.9550) è disponibile. Scarica e installa`); feature updates (on
2026-10-02 26H2 was offered as optional to every 25H2 host of a lab, `Upgrades`);
optional drivers. `wu-run-optional-upgrades` kept the revision (26200.9457 became
26300.9457).

Leaving the preview out is harmless and what Microsoft intends without an update
policy: *Enable optional updates* (`AllowOptionalContent`) is not configured by default,
and the preview content ships in the next month's security cumulative. Setting
`TargetReleaseVersion` to `26H2` on a 25H2 host (with or without `ProductVersion`) did
not bring the feature update to `wu-run-upgrades`: it hid it from both searches until
the policy was removed.

On hardware Windows rates unsupported (TPM 1.2, an unsupported CPU: `RedReason CpuFms
Tpm`) 26H2 is not offered even as optional, also with
`AllowUpgradesWithUnsupportedTPMOrCPU=1`, and sometimes not on a green verdict either.
The enablement package KB5121794 (a 173 KB `.msu` on Microsoft's CDN, not in the
Update Catalog; needs KB5124010 or a later cumulative) moves 25H2 to 26H2 in 2–3
minutes with one restart. The Enterprise Evaluation test VMs were not offered 26H2.

## Metered connection

A lab PC whose downloads never started (`0x80240034` in the history for weeks, BITS
in TransientError on the transfer cost policy, Edge Update logging `download
prohibited [Metered]` with `0x80040825`) had its Ethernet marked metered by hand:
`HKLM\SOFTWARE\Microsoft\DusmSvc\Profiles\<InterfaceGuid>\*` `UserCost=2`. It looks
like a damaged store; check the connection cost first. Fix: `UserCost=0`, restart
`DusmSvc`, then `UsoClient StartScan`/`StartDownload` (the COM downloader from SSH gets
`E_ACCESSDENIED`). To push Edge Update afterwards: delete `LastChecked` under
`HKLM\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate` and start the scheduled task
`MicrosoftEdgeUpdateTaskMachineUA` (`MicrosoftEdgeUpdate.exe /ua` from SSH runs in user
mode and fails with `0x80070002`).

## sync_ui

Seen on 27 PCs on 2026-11-02 after `wu-run-optional-updates`: Settings kept offering
the installed update (*Scarica e installa*), or showed it failed (*Aggiornamenti non
riusciti*, "no updates published for this edition") once the orchestrator tried it.
`UsoClient StartScan` from SSH, the same as SYSTEM, and the *UpdateOrchestrator\Schedule
Scan* task end without error and record no scan (22 hosts); only `StartInteractiveScan`
in the user's session does.

## reset

Seen on two hosts on 2026-10-21 after a cumulative installed by hand with DISM: history
entries left in progress with `0x80242014`, `RebootRequired` set, a reboot asked at every
logon that changes nothing, a "versione di ripristino" of an older release offered.

## The 35-day picker

On 25H2 (26200) and 26H2 (26300) the Settings date picker ("Sospendi aggiornamenti →
Seleziona data") ignores `FlightSettingsMaxPauseDays` and stops at 35 days, even with
`max_pause_days-6-m`, Settings reopened and `UsoSvc` restarted. It follows the
`SetMaxPauseDays` policy (`HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate`, CSP
`Update/SetMaxPauseDays`), which accepts 1–35 and can only shorten it (14 cuts it to 14;
168 is discarded for 35). A pause written to the registry is still accepted beyond 35
days: Settings shows "Gli aggiornamenti sono stati sospesi fino al …" with that date and
"Riprendi aggiornamenti" works. Microsoft does not document such pauses, and nobody has
checked one holds for its full length.

Up to v0.5.2 a month counted 28 days for both `pause` and `max_pause_days`
(`wu-pause-3-m` now pauses 89 to 92 days, not 84).
