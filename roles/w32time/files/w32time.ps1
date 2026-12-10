# w32time: configure, check and resync the Windows Time service.
#
# The host is a workgroup host or a domain member, and the mode follows:
#   ntp     the host polls the servers given, in client mode (flag 0x8). Not 0x9
#           (SpecialPollInterval), the Windows default: with it the peer stays
#           pending for a whole interval after every start of the service, so a
#           host switched on in the morning keeps the CMOS time for hours;
#   domain  the host takes signed time from a DC (Type NT5DS, domain hierarchy);
#   policy  Group Policy sets W32Time: nothing is written, the rest still works.
#
# w32tm prints localised text and its exit code says nothing (a resync that
# worked prints "no time data was available" and exits 0): what is parsed are
# the offsets of /stripchart, the position of the lines of /query /status, the
# registry and the event ids.
param(
    [ValidateSet('info', 'on', 'resync', 'off')][string]$Action = 'info',
    [ValidateSet('auto', 'ntp', 'domain')][string]$Mode = 'auto',
    [string[]]$Servers = @('time.windows.com'),
    [int]$PollInterval = 3600,
    [bool]$OverrideDomain = $false,
    [double]$MaxOffset = 2,
    [int]$ResyncTimeout = 60,
    [hashtable]$Defaults = @{}
)

$ErrorActionPreference = 'Stop'
$Ansible.Changed = $false

$svcKey = 'HKLM:\SYSTEM\CurrentControlSet\Services\W32Time'
$paramKey = "$svcKey\Parameters"
$configKey = "$svcKey\Config"
$policyKey = 'HKLM:\SOFTWARE\Policies\Microsoft\W32Time'
$messages = [System.Collections.Generic.List[string]]::new()

function Get-RegValue([string]$Path, [string]$Name) {
    $p = Get-ItemProperty -LiteralPath $Path -Name $Name -ErrorAction SilentlyContinue
    if ($p) { return $p.$Name }
    return $null
}

function Get-Config {
    $svc = Get-Service W32Time
    [ordered]@{
        type       = Get-RegValue $paramKey 'Type'
        ntp_server = Get-RegValue $paramKey 'NtpServer'
        min_poll   = Get-RegValue $configKey 'MinPollInterval'
        max_poll   = Get-RegValue $configKey 'MaxPollInterval'
        max_pos    = [uint32](Get-RegValue $configKey 'MaxPosPhaseCorrection')
        max_neg    = [uint32](Get-RegValue $configKey 'MaxNegPhaseCorrection')
        start      = Get-RegValue $svcKey 'Start'
        delayed    = Get-RegValue $svcKey 'DelayedAutostart'
        status     = "$($svc.Status)"
    }
}

function Get-Policy {
    if (-not (Test-Path $policyKey)) { return $null }
    $values = [ordered]@{}
    foreach ($k in @(Get-Item $policyKey) + @(Get-ChildItem $policyKey -Recurse)) {
        foreach ($n in $k.GetValueNames()) {
            $rel = $k.Name -replace '^.*\\W32Time\\?', ''
            $values[(($rel, $n) | Where-Object { $_ }) -join '\'] = $k.GetValue($n)
        }
    }
    if ($values.Count -eq 0) { return $null }
    return $values
}

# nltest, not .NET: Domain.GetComputerDomain() needs a domain account, and the
# connection may be a local one. The labels of nltest are localised: the first
# \\name of its output is the DC.
function Get-DomainDc {
    $ErrorActionPreference = 'Continue'
    $out = (nltest /dsgetdc: 2>$null) -join "`n"
    if ($out -match '\\\\([^\s\\|]+)') { return $Matches[1] }
    return $null
}

function Get-Source {
    $ErrorActionPreference = 'Continue'
    $out = (w32tm /query /source 2>$null) -join ' '
    if ($LASTEXITCODE -ne 0) { return $null }
    return $out.Trim()
}

# Offset of this host from Target, in seconds, positive when the host is behind:
# the median of the samples of w32tm /stripchart, $null when none came back.
function Measure-Offset([string]$Target) {
    $ErrorActionPreference = 'Continue'
    if (-not $Target) { return $null }
    $samples = @(w32tm /stripchart /computer:$Target /samples:3 /dataonly 2>$null |
        ForEach-Object { if ($_ -match ',\s*([+-]\d+\.\d+)s\s*$') { [double]$Matches[1] } })
    if ($samples.Count -eq 0) { return $null }
    $sorted = @($samples | Sort-Object)
    return [Math]::Round($sorted[[int][Math]::Floor($sorted.Count / 2)], 3)
}

# w32tm /query /status: always the same lines in the same order, whatever the
# language: 0 leap indicator, 1 stratum, 6 last successful sync, 7 source.
function Get-Status {
    $ErrorActionPreference = 'Continue'
    $lines = @(w32tm /query /status 2>$null)
    if ($LASTEXITCODE -ne 0 -or $lines.Count -lt 8) { return $null }
    $value = { param($l) ($l -split ':\s*', 2)[1] }
    $num = { param($l) if ((& $value $l) -match '^\s*(-?\d+)') { [int]$Matches[1] } }
    $last = $null
    $d = [datetime]::MinValue
    if ([datetime]::TryParse((& $value $lines[6]), [Globalization.CultureInfo]::CurrentCulture,
            [Globalization.DateTimeStyles]::None, [ref]$d)) {
        $last = $d
    }
    [ordered]@{
        leap      = & $num $lines[0]
        stratum   = & $num $lines[1]
        last_sync = $last
    }
}

function Get-ClockJumps {
    $boot = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime
    @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-General'; Id = 1; StartTime = $boot.AddMinutes(-5) } -ErrorAction SilentlyContinue |
        ForEach-Object {
            $new = [datetime]$_.Properties[0].Value
            $old = [datetime]$_.Properties[1].Value
            $delta = [Math]::Round(($new - $old).TotalSeconds, 1)
            if ([Math]::Abs($delta) -ge 60) {
                [ordered]@{ at = $_.TimeCreated.ToString('s'); seconds = $delta }
            }
        } | Select-Object -First 5)
}

function Get-LastTimeEvent {
    $e = Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Time-Service'; Level = 2, 3 } -MaxEvents 1 -ErrorAction SilentlyContinue
    if (-not $e) { return $null }
    $m = ($e.Message -replace '\s+', ' ').Trim()
    [ordered]@{ at = $e.TimeCreated.ToString('s'); id = $e.Id; message = $m.Substring(0, [Math]::Min(200, $m.Length)) }
}

function Invoke-W32tm([string[]]$Arguments) {
    $ErrorActionPreference = 'Continue'
    $out = (& w32tm @Arguments 2>&1) -join ' '
    $messages.Add("w32tm $($Arguments -join ' '): $($out.Trim())")
}

# A DWORD is written as Int32: 0xFFFFFFFF (the phase correction limit of a
# domain member) as -1.
function Set-Dword([string]$Path, [string]$Name, [uint32]$Value) {
    $v = [BitConverter]::ToInt32([BitConverter]::GetBytes($Value), 0)
    New-ItemProperty -LiteralPath $Path -Name $Name -PropertyType DWord -Value $v -Force | Out-Null
}

$cs = Get-CimInstance Win32_ComputerSystem
$member = [bool]$cs.PartOfDomain
$result = [ordered]@{
    action     = $Action
    membership = if ($member) { 'domain' } else { 'workgroup' }
    domain     = if ($member) { $cs.Domain } else { $null }
    mode       = $null
    error      = $null
}

# --- the mode ---------------------------------------------------------------
$policy = Get-Policy
if ($cs.DomainRole -ge 4) {
    $result.error = 'domain controller: its time is the domain''s reference, not managed here'
}
elseif ($Action -eq 'off') {
    # off goes back to what Windows does on a host like this one, whatever the mode
    $result.mode = $result.membership -replace 'workgroup', 'ntp'
}
elseif ($Mode -eq 'domain' -and -not $member) {
    $result.error = 'mode domain on a host that is not a domain member'
}
elseif ($Mode -eq 'ntp' -and $member -and -not $OverrideDomain) {
    $result.error = "mode ntp on a member of $($cs.Domain): it would stop following the DC. Set win_workman_w32time_override_domain to do it anyway"
}
elseif ($Mode -eq 'auto') {
    $result.mode = $result.membership -replace 'workgroup', 'ntp'
}
else {
    $result.mode = $Mode
}
if ($policy) {
    $result.policy = $policy
    if ($Action -in 'on', 'off' -and -not $result.error) {
        $messages.Add('Group Policy sets W32Time: configuration left as the policy has it')
    }
}

if ($result.error) {
    $result.config = Get-Config
    $result.messages = $messages
    $Ansible.Result = $result
    return
}

# --- on / off: the configuration --------------------------------------------
$restart = $false
if ($Action -in 'on', 'off' -and -not $policy) {
    $cfg = Get-Config
    if ($Action -eq 'on' -and $result.mode -eq 'ntp') {
        $maxPoll = [int][Math]::Floor([Math]::Log($PollInterval, 2))
        $wanted = @{ servers = (($Servers | ForEach-Object { "$_,0x8" }) -join ' '); max_poll = $maxPoll; min_poll = [Math]::Min(10, $maxPoll) }
    }
    elseif ($result.mode -eq 'ntp') {
        $wanted = $Defaults.ntp
    }
    else {
        $wanted = $Defaults.domain
    }
    if ($result.mode -eq 'ntp') {
        if ($cfg.type -ne 'NTP' -or $cfg.ntp_server -ne $wanted.servers) {
            Invoke-W32tm @('/config', "/manualpeerlist:$($wanted.servers)", '/syncfromflags:manual', '/update')
            $restart = $true
        }
    }
    elseif ($cfg.type -ne 'NT5DS') {
        Invoke-W32tm @('/config', '/syncfromflags:domhier', '/update')
        $restart = $true
    }
    if ($cfg.min_poll -ne $wanted.min_poll -or $cfg.max_poll -ne $wanted.max_poll) {
        Set-Dword $configKey 'MinPollInterval' ([int]$wanted.min_poll)
        Set-Dword $configKey 'MaxPollInterval' ([int]$wanted.max_poll)
        $restart = $true
    }
    # Automatic (delayed start): already so on Windows 11 25H2, besides the
    # triggers (domain join, network), which stay as they are.
    if ($cfg.start -ne 2 -or $cfg.delayed -ne 1) {
        sc.exe config w32time start= delayed-auto | Out-Null
        $messages.Add('service set to automatic (delayed start)')
        $Ansible.Changed = $true
    }
    if ($restart) {
        $Ansible.Changed = $true
        if ((Get-Service W32Time).Status -eq 'Running') { Restart-Service W32Time }
    }
}
if ($Action -in 'on', 'resync' -and (Get-Service W32Time).Status -ne 'Running') {
    Start-Service W32Time
    $messages.Add('service started')
}

# --- the reference to measure against ---------------------------------------
$source = Get-Source
$target = $null
if ($source -and $source -notmatch 'CMOS|Free-running|VM IC') { $target = ($source -split ',')[0].Trim() }
elseif ($result.mode -eq 'domain') { $target = Get-DomainDc }
else {
    $peer = (Get-RegValue $paramKey 'NtpServer') -split '\s+' | Where-Object { $_ } | Select-Object -First 1
    if ($peer) { $target = ($peer -split ',')[0] }
}
$result.target = $target

# --- on / resync: the clock --------------------------------------------------
if ($Action -in 'on', 'resync') {
    $before = Measure-Offset $target
    $result.offset_before = $before
    # W32Time only steps the clock past MaxAllowedPhaseOffset (1 s on a workgroup
    # host, 300 s on a domain member) and below Max{Pos,Neg}PhaseCorrection
    # (15 h on a workgroup host): within the first it slews, for minutes or
    # hours, past the second it refuses. For an offset above MaxOffset both are
    # moved for this resync, and put back after it.
    $saved = [ordered]@{}
    $allowed = [double](Get-RegValue $configKey 'MaxAllowedPhaseOffset')
    $cfg = Get-Config
    $limit = [Math]::Min([double]$cfg.max_pos, [double]$cfg.max_neg)
    try {
        if ($null -ne $before -and [Math]::Abs($before) -gt $MaxOffset) {
            if ($allowed -gt 1) {
                $saved.MaxAllowedPhaseOffset = [uint32]$allowed
                Set-Dword $configKey 'MaxAllowedPhaseOffset' 1
            }
            if ([Math]::Abs($before) -ge $limit) {
                $saved.MaxPosPhaseCorrection = $cfg.max_pos
                $saved.MaxNegPhaseCorrection = $cfg.max_neg
                Set-Dword $configKey 'MaxPosPhaseCorrection' ([uint32]::MaxValue)
                Set-Dword $configKey 'MaxNegPhaseCorrection' ([uint32]::MaxValue)
                $messages.Add("offset $before s past the phase correction limit ($limit s): limit lifted for the resync")
            }
            if ($saved.Count -gt 0) { Invoke-W32tm @('/config', '/update') }
        }
        $resyncArgs = if ($result.mode -eq 'domain') { @('/resync', '/rediscover') } else { @('/resync', '/force') }
        $deadline = (Get-Date).AddSeconds($ResyncTimeout)
        $after = $null
        do {
            Invoke-W32tm $resyncArgs
            Start-Sleep -Seconds 3
            $after = Measure-Offset $target
            if ($null -ne $after -and [Math]::Abs($after) -le $MaxOffset) { break }
            Start-Sleep -Seconds 5
        } while ((Get-Date) -lt $deadline)
    }
    finally {
        if ($saved.Count -gt 0) {
            foreach ($k in $saved.Keys) { Set-Dword $configKey $k $saved[$k] }
            Invoke-W32tm @('/config', '/update')
        }
    }
    if ($null -ne $before -and [Math]::Abs($before) -gt $MaxOffset) {
        $Ansible.Changed = $true
        # The sync that moved the clock is stamped with the time before the
        # move (days off, after a large one), and info would call it stale:
        # one more, now that the clock is right.
        if ($null -ne $after -and [Math]::Abs($after) -le $MaxOffset) {
            Invoke-W32tm $resyncArgs
            Start-Sleep -Seconds 3
        }
    }
    if ($null -eq $after) {
        $result.error = if ($result.mode -eq 'domain') { "no time from the DC ${target}: does it serve NTP (chrony or ntpd with ntp_signd)?" } else { "no time from $target" }
    }
    elseif ([Math]::Abs($after) -gt $MaxOffset) {
        $result.error = "offset still $after s after $ResyncTimeout s"
    }
}

# --- the state, for every action ---------------------------------------------
$status = Get-Status
$offset = if ($Action -in 'on', 'resync') { $after } else { Measure-Offset $target }
$cfg = Get-Config
$result.config = [ordered]@{
    type     = $cfg.type
    servers  = if ($cfg.type -eq 'NTP') { $cfg.ntp_server } else { $null }
    min_poll = $cfg.min_poll
    max_poll = $cfg.max_poll
    service  = "$($cfg.status), start $($cfg.start)$(if ($cfg.delayed -eq 1) { ' delayed' })"
}
$result.source = Get-Source
$result.offset = $offset
$result.stratum = if ($status) { $status.stratum } else { $null }
$result.last_sync = if ($status -and $status.last_sync) { $status.last_sync.ToString('s') } else { $null }
$result.clock_jumps = @(Get-ClockJumps)
$result.last_event = Get-LastTimeEvent

$maxPollSeconds = [Math]::Pow(2, [int]$cfg.max_poll)
# Not the leap indicator: it stays 3 (unsynchronised) for a while after a sync
$synced = $status -and $status.last_sync -and $result.source -and $result.source -notmatch 'CMOS|Free-running'
$result.verdict =
if ($policy) { 'policy' }
elseif ($null -eq $offset -and $result.mode -eq 'domain') { 'dc_no_ntp' }
elseif ($null -eq $offset) { 'unreachable' }
elseif ([Math]::Abs($offset) -gt $MaxOffset) { 'offset' }
elseif (-not $synced) { 'cmos' }
elseif ($status.last_sync -and ((Get-Date) - $status.last_sync).TotalSeconds -gt 2 * $maxPollSeconds) { 'stale' }
else { 'ok' }

$result.messages = @($messages)
$Ansible.Result = $result
