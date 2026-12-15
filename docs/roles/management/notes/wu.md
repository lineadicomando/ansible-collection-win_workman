# wu — field notes

Observations behind the design of [`wu`](../wu.md); not needed to run the role.

## Failed rounds tried again

On a lab of 27 laptops whose pause had expired, 8 failed with `0x80240016` on the
cumulative (the Update Orchestrator was installing it, client `UpdateAgentLCU` in the
Setup log), and 4 with `0x8024401C` (all downloading at once on one Wi-Fi access point);
a second run with a restart, and with 6 hosts at a time, cleared all of them. Hence the
retry families and the advice to keep Wi-Fi runs to forks 5–8.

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
