# Read-only state of component servicing: see tasks/servicing_state.yaml.
param([int]$TiWorkerMinAge = 120, [int]$CbsQuietMinutes = 5, [long]$CbsMaxBytes = 64MB)

$Ansible.Changed = $false
$now = Get-Date
$reasons = @()
$since = $null

$boot = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime
$events = @(Get-WinEvent -FilterHashtable @{ LogName = 'Setup'; Id = 1013, 1014; StartTime = $boot } -ErrorAction SilentlyContinue |
    Sort-Object TimeCreated)
$repair = $events | Where-Object { $_.Id -eq 1013 -and "$($_.Properties[1].Value)" -eq '1' } | Select-Object -Last 1
if ($repair -and -not ($events | Where-Object { $_.Id -eq 1014 -and $_.TimeCreated -gt $repair.TimeCreated })) {
    $reasons += "automatic repair of the component store (AutomaticCorruptionRepairTool) since $($repair.TimeCreated.ToString('yyyy-MM-dd HH:mm'))"
    $since = $repair.TimeCreated
}

# CBS sessions open in the running TiWorker, read from CBS.log (and from the
# newest CbsPersist_*.log written since the boot, where CBS.log rotates):
# - a maintenance pass (client CbsTask or Arbiter): Maint: processing started
#   until Maint: processing complete; Maint: begin deep clean, or the
#   Maint: Deepclean lines, mark the deep cleanup, which removes the packages
#   Windows deems superseded. Each package it removes runs as an Exec session
#   of its own, counted in the pass;
# - a package being installed or removed: Exec: Processing started (client,
#   session, package) until Exec: Processing complete or Session: <id>
#   finalized;
# - in either, Scavenge: Begin with no Scavenge: Completed yet: files being
#   deleted from the store.
# A deep cleanup writes tens of MB in minutes and a cumulative update hundreds,
# so no fixed tail is enough: the log is read backwards in blocks of 4 MB up to
# the newest line that settles each kind (CBS runs one session at a time) or
# the start of the running TiWorker (Starting TiWorker initialization: no
# older session can still be open), at most $CbsMaxBytes; past that the
# TiWorker test below still applies. Not by time: CBS.log is not strictly in
# time order. Shared handle: TrustedInstaller keeps the log open.
$cbsDir = Join-Path $env:windir 'Logs\CBS'
$cbsPath = Join-Path $cbsDir 'CBS.log'
$cbs = Get-Item -LiteralPath $cbsPath -ErrorAction SilentlyContinue
$tiWorker = Get-Process -Name TiWorker -ErrorAction SilentlyContinue | Sort-Object StartTime | Select-Object -First 1
$openSessions = @()
if ($cbs -and $tiWorker) {
    $lineRegex = [regex]('(?m)^(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d), Info\s+CBS\s+' +
        '(Starting TiWorker initialization|Exec: Processing (?:started|complete)\.[^\r\n]*|Maint: [^\r\n]*|Scavenge: (?:Begin|Completed)[^\r\n]*|Session: \S+ finalized[^\r\n]*)')
    $scan = @{ Maint = $null; MaintClient = ''; MaintStart = ''; MaintEnd = ''; Deep = $false; Phase = $null; Removed = ''
        Exec = $null; ExecClient = ''; ExecStart = ''; ExecPackage = ''; Closed = @{}; Scavenge = $null; Done = $false }
    $files = @($cbsPath)
    $persist = Get-ChildItem -LiteralPath $cbsDir -Filter 'CbsPersist_*.log' -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -gt $boot } | Sort-Object LastWriteTime | Select-Object -Last 1
    if ($persist) { $files += $persist.FullName }
    $budget = [long]$CbsMaxBytes
    foreach ($file in $files) {
        if ($scan.Done -or $budget -le 0) { break }
        try { $stream = [IO.File]::Open($file, 'Open', 'Read', 'ReadWrite, Delete') } catch { continue }
        try {
            $position = $stream.Length
            $carry = New-Object byte[] 0
            while ($position -gt 0 -and -not $scan.Done -and $budget -gt 0) {
                $size = [int][Math]::Min([Math]::Min(4MB, $position), $budget)
                $position -= $size; $budget -= $size
                $block = New-Object byte[] ($size + $carry.Length)
                [void]$stream.Seek($position, 'Begin')
                $read = 0
                while ($read -lt $size) { $n = $stream.Read($block, $read, $size - $read); if ($n -le 0) { break }; $read += $n }
                [Array]::Copy($carry, 0, $block, $size, $carry.Length)
                # The partial first line goes with the next, older block
                $start = 0
                if ($position -gt 0) {
                    $start = [Array]::IndexOf($block, [byte]10) + 1
                    $carry = New-Object byte[] $start
                    [Array]::Copy($block, 0, $carry, 0, $start)
                }
                $lines = $lineRegex.Matches([Text.Encoding]::UTF8.GetString($block, $start, $block.Length - $start))
                for ($i = $lines.Count - 1; $i -ge 0 -and -not $scan.Done; $i--) {
                    $time = $lines[$i].Groups[1].Value; $message = $lines[$i].Groups[2].Value
                    if ($message -eq 'Starting TiWorker initialization') {
                        $scan.Done = $true
                    } elseif ($message -match '^Maint: processing complete') {
                        if (-not $scan.Maint) { $scan.Maint = 'closed'; $scan.MaintEnd = $time }
                    } elseif ($message -match '^Maint: processing started\.\s+Client: ([^,]+),\s*Session: ') {
                        if (-not $scan.Maint) { $scan.Maint = 'open'; $scan.MaintClient = $Matches[1]; $scan.MaintStart = $time }
                    } elseif ($message -match '^Maint: (begin deep clean|Deepclean)') {
                        if (-not $scan.Maint) {
                            $scan.Deep = $true
                            if ($message -match 'packages removed: (\d+)' -and -not $scan.Removed) { $scan.Removed = $Matches[1] }
                            if ($message -match '^Maint: begin (.+)$' -and $null -eq $scan.Phase) { $scan.Phase = $Matches[1] }
                        }
                    } elseif ($message -match '^Maint: (begin|end) ([^,]+)') {
                        # The step the pass is at: none between an end and the next begin
                        if (-not $scan.Maint -and $null -eq $scan.Phase) { $scan.Phase = if ($Matches[1] -eq 'begin') { $Matches[2] } else { '' } }
                    } elseif ($message -match '^Scavenge: (Begin|Completed)') {
                        if (-not $scan.Scavenge) { $scan.Scavenge = $Matches[1] }
                    } elseif ($message -match '^Exec: Processing complete\.\s+Session: ([^\s,]+)') {
                        if (-not $scan.Exec) { $scan.Exec = 'closed' }
                    } elseif ($message -match '^Session: (\S+) finalized') {
                        $scan.Closed[$Matches[1]] = $true
                    } elseif ($message -match '^Exec: Processing started\.\s+Client: ([^,]+),\s*Session: ([^,]+),\s*Package: ([^,\s]+)') {
                        if (-not $scan.Exec) {
                            $scan.Exec = if ($scan.Closed.ContainsKey($Matches[2])) { 'closed' } else { 'open' }
                            $scan.ExecClient = $Matches[1]; $scan.ExecStart = $time
                            $scan.ExecPackage = $Matches[3] -replace '~31bf3856ad364e35~[^~]*~[^~]*~', ' '
                        }
                    }
                    if ($scan.Maint -and $scan.Exec) { $scan.Done = $true }
                }
            }
        } finally { $stream.Close() }
    }
    $scavenging = if ($scan.Scavenge -eq 'Begin') { ', deleting files (scavenge)' } else { '' }
    $execOpen = $scan.Exec -eq 'open' -and -not ($scan.MaintEnd -and $scan.ExecStart -le $scan.MaintEnd)
    if ($scan.Maint -eq 'open') {
        $what = if ($scan.Deep) { 'deep cleanup of the store' } else { 'maintenance of the store' }
        if ($scan.Removed) { $what += ", $($scan.Removed) packages removed" }
        if ($scan.Phase -and $scan.Phase -notin 'deep clean', 'scavenge') { $what += ", now: $($scan.Phase)" }
        if ($execOpen -and $scan.ExecClient -eq $scan.MaintClient -and $scan.ExecStart -ge $scan.MaintStart) {
            if ($scan.Phase -eq 'deep clean') { $what += ", removing $($scan.ExecPackage)" }
            $execOpen = $false
        }
        $openSessions += @{ What = $what + $scavenging; Client = $scan.MaintClient; Start = $scan.MaintStart }
        $scavenging = ''
    }
    if ($execOpen) {
        $openSessions += @{ What = "servicing $($scan.ExecPackage)$scavenging"; Client = $scan.ExecClient; Start = $scan.ExecStart }
    }
    foreach ($session in $openSessions) {
        $start = [datetime]::ParseExact($session.Start, 'yyyy-MM-dd HH:mm:ss', $null)
        $reasons += "$($session.What) (CBS client $($session.Client)) since $($start.ToString('yyyy-MM-dd HH:mm'))"
        if (-not $since -or $start -lt $since) { $since = $start }
    }
}

# TiWorker also starts for a few seconds at a time (Store apps, update
# scans): without a session named above, only an old one with CBS.log still
# being written counts.
if ($openSessions.Count -eq 0 -and $tiWorker -and ($now - $tiWorker.StartTime).TotalSeconds -gt $TiWorkerMinAge -and
    $cbs -and ($now - $cbs.LastWriteTime).TotalMinutes -lt $CbsQuietMinutes) {
    $reasons += "servicing session (TiWorker) since $($tiWorker.StartTime.ToString('yyyy-MM-dd HH:mm'))"
    if (-not $since -or $tiWorker.StartTime -lt $since) { $since = $tiWorker.StartTime }
}

foreach ($process in @(Get-Process -Name dism, DismHost, sfc -ErrorAction SilentlyContinue | Sort-Object StartTime)) {
    $reasons += "$($process.Name).exe running since $($process.StartTime.ToString('yyyy-MM-dd HH:mm'))"
    if (-not $since -or $process.StartTime -lt $since) { $since = $process.StartTime }
}

$cbsKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing'
$rebootPending = @()
if (Test-Path -Path (Join-Path $cbsKey 'RebootPending')) {
    $rebootPending += 'CBS RebootPending'
}
if (Test-Path -LiteralPath (Join-Path $env:windir 'WinSxS\pending.xml')) {
    $rebootPending += 'WinSxS pending.xml'
}

# Flags of CBS that make the next servicing session (or boot) repair the
# store: Corrupt, set when CBS finds corruption; AutoRepairNeeded, set when
# an automatic repair could not run inside the session that wanted it.
$repairPending = @()
$cbsValues = Get-ItemProperty -Path $cbsKey -ErrorAction SilentlyContinue
foreach ($name in 'Corrupt', 'AutoRepairNeeded') {
    $value = $cbsValues.$name
    if ($null -ne $value -and "$value" -ne '0') { $repairPending += "CBS $name=$value" }
}

$Ansible.Result = @{
    busy           = ($reasons.Count -gt 0)
    reasons        = $reasons
    since          = if ($since) { $since.ToString('s') } else { '' }
    reboot_pending = $rebootPending
    repair_pending = $repairPending
}
