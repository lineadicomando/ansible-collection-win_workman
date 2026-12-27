# Read-only history of component servicing since a date: see tasks/cbs_history.yaml.
param([string]$Since = '', [int]$MaxLines = 200)

$Ansible.Changed = $false
$sinceTime = if ($Since) { [datetime]::Parse($Since, [Globalization.CultureInfo]::InvariantCulture) } else { (Get-Date).AddDays(-7) }

# The logs: CBS.log, the rotated CbsPersist_<yyyyMMddHHmmss>.log and the archived
# CbsPersist_*.cab, whose content may be another .cab or the .log itself. A rotated
# log ends at the time in its name, or later (its last write); one that ended before
# $Since is skipped. Read in time order, oldest first, so that the lines of a pass
# follow each other across a rotation.
$cbsDir = Join-Path $env:windir 'Logs\CBS'
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('cbs_history_' + [guid]::NewGuid().ToString('N'))
$files = @()
$skipped = @()
function Get-LogEnd($item) {
    $end = $item.LastWriteTime
    if ($item.BaseName -match '^CbsPersist_(\d{14})$') {
        $named = [datetime]::ParseExact($Matches[1], 'yyyyMMddHHmmss', $null)
        if ($named -gt $end) { $end = $named }
    }
    $end
}
# Whatever the extension says: the file inside a CbsPersist_*.cab is named .cab and is
# either another cabinet or the log as plain text.
function Test-Cabinet([string]$path) {
    $b = New-Object byte[] 4
    $fs = [IO.File]::Open($path, 'Open', 'Read', 'ReadWrite, Delete')
    try { $n = $fs.Read($b, 0, 4) } finally { $fs.Dispose() }
    $n -eq 4 -and [Text.Encoding]::ASCII.GetString($b) -eq 'MSCF'
}
function Expand-Cab([string]$cab, [string]$dest, [int]$depth) {
    New-Item -ItemType Directory -Path $dest -Force | Out-Null
    & "$env:windir\System32\expand.exe" $cab "-F:*" $dest 2>&1 | Out-Null
    $out = @()
    foreach ($f in Get-ChildItem -LiteralPath $dest -File) {
        if (Test-Cabinet $f.FullName) {
            if ($depth -lt 3) { $out += Expand-Cab $f.FullName (Join-Path $dest ('x' + $depth + '_' + $f.BaseName)) ($depth + 1) }
        } else { $out += $f.FullName }
    }
    $out
}
try {
    $logs = Get-ChildItem -LiteralPath $cbsDir -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -eq 'CBS.log' -or $_.Name -like 'CbsPersist_*.log' -or $_.Name -like 'CbsPersist_*.cab' }
    $ordered = $logs | Sort-Object @{ Expression = { if ($_.Name -eq 'CBS.log') { [datetime]::MaxValue } else { Get-LogEnd $_ } } }
    foreach ($item in $ordered) {
        if ($item.Name -ne 'CBS.log' -and (Get-LogEnd $item) -lt $sinceTime) { continue }
        if ($item.Extension -eq '.cab') {
            $inner = @(Expand-Cab $item.FullName (Join-Path $tmp $item.BaseName) 0)
            if ($inner.Count -eq 0) { $skipped += "$($item.Name): nothing readable inside" }
            foreach ($f in $inner) { $files += @{ Name = $item.Name; Path = $f; End = (Get-LogEnd $item) } }
        } else {
            $end = if ($item.Name -eq 'CBS.log') { [datetime]::MaxValue } else { Get-LogEnd $item }
            $files += @{ Name = $item.Name; Path = $item.FullName; End = $end }
        }
    }

    # One pass over each file. Columns are padded (two spaces before Client:), so \s+.
    # CBS.log is not strictly in time order: each line is filtered on its own time.
    $lineRx = [regex]('^(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d), \w+\s+CBS\s+(.*)$')
    $events = New-Object System.Collections.Generic.List[object]
    $cleanups = New-Object System.Collections.Generic.List[object]
    $deep = $null
    $exec = @{}
    $startup = $null
    # Store corruption checks (DISM ScanHealth and RestoreHealth, the automatic repair):
    # a session of the client that asked, the corrupt payload files, the totals
    $scans = New-Object System.Collections.Generic.List[object]
    $scan = $null
    function Add-Event([datetime]$t, [string]$text) { $events.Add([pscustomobject]@{ Time = $t; Seq = $events.Count; Text = $text }) }
    function Get-Build([string]$pkg) {
        if ($pkg -match '(\d{5}\.\d+)(?:\.\d+\.\d+)?$') { $Matches[1] } else { 'other' }
    }
    # Dot-sourced (. $closeStartup): it clears $startup in this scope
    $closeStartup = {
        if ($startup) {
            $s = $startup
            Add-Event $s.Time ("startup processing (after a reboot): {0} package(s) -> {1}" -f $s.Count,
                (($s.States.GetEnumerator() | Sort-Object Name | ForEach-Object { "$($_.Name) $($_.Value)" }) -join ', '))
            $startup = $null
        }
    }
    foreach ($file in $files) {
        try {
            $stream = [IO.File]::Open($file.Path, 'Open', 'Read', 'ReadWrite, Delete')
        } catch { $skipped += "$($file.Name): $($_.Exception.Message)"; continue }
        $reader = New-Object IO.StreamReader($stream)
        try {
            while ($null -ne ($line = $reader.ReadLine())) {
                # Cheap test first: a cumulative writes hundreds of MB
                if (-not ($line.Contains('Maint: ') -or $line.Contains('Exec: Processing') -or
                        $line.Contains('Scavenge: ') -or $line.Contains('Startup: Package') -or
                        $line.Contains('Corrupt'))) { continue }
                $m = $lineRx.Match($line)
                if (-not $m.Success) { continue }
                $t = [datetime]::ParseExact($m.Groups[1].Value, 'yyyy-MM-dd HH:mm:ss', $null)
                if ($t -lt $sinceTime) { continue }
                $msg = $m.Groups[2].Value
                if ($msg -notmatch '^Startup: Package') { . $closeStartup }
                switch -regex ($msg) {
                    '^Maint: processing started\.\s+Client: ([^,]+), Session: (\S+)' {
                        Add-Event $t "maintenance pass started (client $($Matches[1]))"; break }
                    '^Maint: processing complete\.\s+Session: \S+\s*(?:\[HRESULT = (\S+)(?: - (\S+))?\])?' {
                        $hr = if ($Matches[2]) { $Matches[2] } else { $Matches[1] }
                        Add-Event $t "maintenance pass complete ($hr)"; break }
                    '^Maint: completed, interruptions: (\d+), \(this pass: time: (\d+) seconds, used space change: (-?\d+) KiB' {
                        # Logged as bytes in an unsigned 64-bit number, then divided by 1024: a
                        # space freed shows as just under 2^54 KiB
                        $kib = [double]$Matches[3]
                        if ($kib -ge 9.0e15) { $kib -= 18014398509481984.0 }
                        Add-Event $t ("maintenance: {0} s, space change {1} MiB, interruptions {2}" -f $Matches[2], [Math]::Round($kib / 1024), $Matches[1]); break }
                    '^Maint: begin deep clean' {
                        $deep = [pscustomobject]@{ Start = $t; End = $null; Pruned = 0; Removed = 0; Packages = New-Object System.Collections.Generic.List[object] }
                        $cleanups.Add($deep)
                        Add-Event $t 'deep cleanup begins'; break }
                    '^Maint: Deepclean: Trying to (prune|uninstall) package (\S+)' {
                        if (-not $deep) {
                            $deep = [pscustomobject]@{ Start = $t; End = $null; Pruned = 0; Removed = 0; Packages = New-Object System.Collections.Generic.List[object] }
                            $cleanups.Add($deep)
                            Add-Event $t 'deep cleanup (begin not in the logs read)'
                        }
                        $deep.Packages.Add([pscustomobject]@{ Action = $Matches[1]; Package = ($Matches[2] -replace '~31bf3856ad364e35', ''); Build = (Get-Build $Matches[2]) })
                        break }
                    '^Maint: Deepclean: packages (pruned|removed): (\d+)' {
                        if ($deep) { if ($Matches[1] -eq 'pruned') { $deep.Pruned = [int]$Matches[2] } else { $deep.Removed = [int]$Matches[2] } }
                        break }
                    '^Maint: end deep clean' {
                        if ($deep) {
                            $deep.End = $t
                            $byBuild = $deep.Packages | Group-Object Build | Sort-Object Name |
                                ForEach-Object { "$($_.Name): $(@($_.Group.Package | Select-Object -Unique).Count)" }
                            Add-Event $t ("deep cleanup ends: {0} pruned, {1} removed; distinct packages by build: {2}" -f $deep.Pruned, $deep.Removed, ($byBuild -join ', '))
                        }
                        $deep = $null; break }
                    '^Scavenge: Begin CSI Store' { Add-Event $t 'scavenge begins (files deleted from the store)'; break }
                    '^Scavenge: Completed, disposition: (\S+)' { Add-Event $t "scavenge completed ($($Matches[1]))"; break }
                    '^Exec: Processing started\.\s+Client: (.+?), Session: (\S+) Package: ([^\s,]+)' {
                        # The deep cleanup removes each package in an Exec session of CbsTask: counted above
                        if ($Matches[1] -ne 'CbsTask') {
                            $exec[$Matches[2]] = [pscustomobject]@{ Time = $t; Client = $Matches[1]; Package = ($Matches[3] -replace '~31bf3856ad364e35', '') }
                        }
                        break }
                    '^Exec: Processing complete\.\s+Session: (\S+) Package: \S+.*?\[HRESULT = (\S+)(?: - (\S+))?\]' {
                        $e = $exec[$Matches[1]]
                        if ($e) {
                            $hr = if ($Matches[3]) { $Matches[3] } else { $Matches[2] }
                            Add-Event $e.Time "package session of $($e.Client): $($e.Package) ($hr, done $($t.ToString('HH:mm')))"
                            $exec.Remove($Matches[1])
                        }
                        break }
                    '^Exec: Session processing started\.\s+Client: ([^,]+), Session\(.*Store Corruption Detect/Repair\)' {
                        $scan = [pscustomobject]@{ Start = $t; End = $null; Client = $Matches[1]; Detected = $null; Repaired = $null; Files = New-Object System.Collections.Generic.List[object] }
                        break }
                    '^\(p\)\s+CSI Payload Corrupt\s+\(\w\)\s+([^\\\s]+)\\(.+)$' {
                        if ($scan) { $scan.Files.Add([pscustomobject]@{ Component = $Matches[1]; File = $Matches[2].Trim() }) }
                        break }
                    '^Total Detected Corruption:\s*(\d+)' {
                        if (-not $scan) { $scan = [pscustomobject]@{ Start = $t; End = $null; Client = 'unknown'; Detected = $null; Repaired = $null; Files = New-Object System.Collections.Generic.List[object] } }
                        # No line of its own: the Setup events 1014/1015 below give the totals
                        $scan.End = $t
                        $scan.Detected = [int]$Matches[1]
                        $scans.Add($scan)
                        break }
                    '^Total Repaired Corruption:\s*(\d+)' {
                        if ($scan -and $null -ne $scan.Detected) { $scan.Repaired = [int]$Matches[1] }
                        $scan = $null
                        break }
                    '^Startup: Package: \S+ completed startup processing, new state: (\w+), original: (\w+)' {
                        if (-not $startup) { $startup = [pscustomobject]@{ Time = $t; Count = 0; States = @{} } }
                        $startup.Count++
                        $k = "$($Matches[2])->$($Matches[1])"
                        $startup.States[$k] = 1 + [int]$startup.States[$k]
                        break }
                }
            }
        } finally { $reader.Dispose() }
        . $closeStartup
    }
    foreach ($e in $exec.Values) { Add-Event $e.Time "package session of $($e.Client): $($e.Package) (no end in the logs read)" }
    foreach ($d in $cleanups | Where-Object { -not $_.End }) {
        Add-Event $d.Start ("deep cleanup with no end in the logs read: {0} package(s) tried" -f $d.Packages.Count)
    }

    # The components the last check found damaged, if it left some unrepaired: the first
    # line of the logs naming each after the last check that found none (or $Since),
    # as its directory (amd64_<name>_<pkt>_<version>_<culture>_<hash>) or as an identity
    # (<Name>, version <v>, arch <a> / <Name>, Culture=..., Version=<v>), and the last
    # write of its WinSxS directory (a file deleted from it changes that time).
    $damaged = $null
    $lastScan = $scans | Select-Object -Last 1
    if ($lastScan -and $lastScan.Files.Count -gt 0 -and ($lastScan.Detected - [int]$lastScan.Repaired) -gt 0) {
        $healthy = $scans | Where-Object { $_.Detected -eq 0 -and $_.End -le $lastScan.Start } | Select-Object -Last 1
        $from = if ($healthy) { $healthy.End } else { $sinceTime }
        $maxComponents = 20
        $groups = @($lastScan.Files | Group-Object Component)
        $pending = New-Object System.Collections.Generic.List[object]
        foreach ($g in ($groups | Select-Object -First $maxComponents)) {
            $c = $g.Name
            $rx = [regex]::Escape($c)
            $token = $c
            $m = [regex]::Match($c, '^(?<arch>[^_]+)_(?<name>.+)_[0-9a-f]{16}_(?<ver>\d+(?:\.\d+){3})_')
            # A long name is cut in the directory (w..ows): only the directory then
            if ($m.Success -and -not $m.Groups['name'].Value.Contains('..')) {
                $name = [regex]::Escape($m.Groups['name'].Value)
                $ver = [regex]::Escape($m.Groups['ver'].Value)
                $rx += "|$name, (?:version $ver, arch $([regex]::Escape($m.Groups['arch'].Value))|Culture=[^,]*, Version=$ver,)"
                $token = $m.Groups['name'].Value
            }
            $dir = Join-Path $env:windir "WinSxS\$c"
            $pending.Add([pscustomobject]@{
                Component = $c; Token = $token; Rx = [regex]::new($rx, 'IgnoreCase')
                Files = @($g.Group | ForEach-Object { $_.File } | Select-Object -Unique)
                FirstSeen = $null; FirstLine = $null; ByScan = $false
                FolderWritten = $(if (Test-Path -LiteralPath $dir) { (Get-Item -LiteralPath $dir).LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss') } else { 'missing' })
            })
        }
        $timeRx = [regex]('^(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d), \w+\s+(.*)$')
        $left = $pending.Count
        foreach ($file in $files) {
            if ($left -eq 0) { break }
            if ($file.End -lt $from) { continue }
            try { $stream = [IO.File]::Open($file.Path, 'Open', 'Read', 'ReadWrite, Delete') } catch { continue }
            $reader = New-Object IO.StreamReader($stream)
            $t = $null
            try {
                while ($left -gt 0 -and $null -ne ($line = $reader.ReadLine())) {
                    $text = $line
                    $m = $timeRx.Match($line)
                    if ($m.Success) {
                        $t = [datetime]::ParseExact($m.Groups[1].Value, 'yyyy-MM-dd HH:mm:ss', $null)
                        $text = $m.Groups[2].Value
                    }
                    if ($null -eq $t -or $t -lt $from) { continue }
                    foreach ($p in $pending) {
                        if ($p.FirstSeen -or $line.IndexOf($p.Token, [StringComparison]::OrdinalIgnoreCase) -lt 0) { continue }
                        if (-not $p.Rx.IsMatch($line)) { continue }
                        $p.FirstSeen = $t.ToString('yyyy-MM-dd HH:mm:ss')
                        $text = ($text -replace '\s+', ' ').Trim()
                        $p.FirstLine = if ($text.Length -gt 220) { $text.Substring(0, 220) + '...' } else { $text }
                        $p.ByScan = $t -ge $lastScan.Start
                        $left--
                    }
                }
            } finally { $reader.Dispose() }
        }
        $dLines = @("check of $($lastScan.End.ToString('yyyy-MM-dd HH:mm:ss')): logs read from $($from.ToString('yyyy-MM-dd HH:mm:ss')), " +
            $(if ($healthy) { 'the last check that found nothing' } else { 'the date (no clean check in the logs read)' }))
        foreach ($p in $pending) {
            $first = if (-not $p.FirstSeen) { 'not named in the logs read' }
                elseif ($p.ByScan) { "first named by the check itself, $($p.FirstSeen): $($p.FirstLine)" }
                else { "first named $($p.FirstSeen): $($p.FirstLine)" }
            $dLines += "$($p.Component) ($($p.Files -join ', ')): directory written $($p.FolderWritten); $first"
        }
        if ($groups.Count -gt $maxComponents) { $dLines += "($($groups.Count - $maxComponents) more component(s) not searched)" }
        $damaged = @{
            Lines       = $dLines
            Check       = $lastScan.End.ToString('yyyy-MM-dd HH:mm:ss')
            HealthyScan = $(if ($healthy) { $healthy.End.ToString('yyyy-MM-dd HH:mm:ss') } else { $null })
            From        = $from.ToString('yyyy-MM-dd HH:mm:ss')
            Omitted     = [Math]::Max(0, $groups.Count - $maxComponents)
            Components  = @($pending | ForEach-Object {
                @{ Component = $_.Component; Files = $_.Files; FirstSeen = $_.FirstSeen; FirstLine = $_.FirstLine
                   ByScan = $_.ByScan; FolderWritten = $_.FolderWritten }
            })
        }
    }

    # Events: restarts and shutdowns (1074 names the process that asked), boots and
    # clean shutdowns (6005, 6006), unexpected ones (6008), Windows Update installs from
    # the Setup log (1, 2, 4) and DISM / automatic repairs (1013, 1014, 1015).
    $system = Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 1074, 6005, 6006, 6008; StartTime = $sinceTime } -ErrorAction SilentlyContinue
    foreach ($ev in $system) {
        switch ($ev.Id) {
            1074 { Add-Event $ev.TimeCreated ("restart or shutdown ({0}) requested by {1} ({2})" -f $ev.Properties[4].Value, ($ev.Properties[0].Value -replace '^.*\\', '' -replace ' \(.*$', ''), $ev.Properties[2].Value) }
            6005 { Add-Event $ev.TimeCreated 'boot (event log started)' }
            6006 { Add-Event $ev.TimeCreated 'clean shutdown (event log stopped)' }
            6008 { Add-Event $ev.TimeCreated 'unexpected shutdown before this boot' }
        }
    }
    # Setup 1 (changes initiated, with the client) and 2/3 (their result) are kept for
    # clients other than CbsTask: the deep cleanup writes a pair per package, already
    # summarised above, and so do the lines inside its span that name no client.
    $setup = Get-WinEvent -FilterHashtable @{ LogName = 'Setup'; Id = 1, 2, 3, 4, 1013, 1014, 1015; StartTime = $sinceTime } -ErrorAction SilentlyContinue |
        Sort-Object TimeCreated
    $windows = @($cleanups | ForEach-Object { @{ From = $_.Start.AddSeconds(-30); To = $(if ($_.End) { $_.End.AddSeconds(30) } else { $_.Start.AddHours(2) }) } })
    $keptPackages = @{}
    foreach ($ev in $setup) {
        $first = ($ev.Message -split "`r?`n" | Where-Object { $_ } | Select-Object -First 1)
        if ($ev.Id -in 1, 2, 3) {
            $inCleanup = @($windows | Where-Object { $ev.TimeCreated -ge $_.From -and $ev.TimeCreated -le $_.To }).Count -gt 0
            $pkg = if ($first -match '[Pp]ackage (.+?)(?:\.| was| could)') { $Matches[1] } else { '' }
            if ($ev.Id -eq 1) {
                if ($inCleanup -or $first -match 'Client id: CbsTask') { continue }
                $keptPackages[$pkg] = $true
            } elseif (-not $keptPackages[$pkg]) { continue }
        }
        if ($first.Length -gt 160) { $first = $first.Substring(0, 160) + '...' }
        $what = switch ($ev.Id) {
            1013 { if ("$($ev.Properties[1].Value)" -eq '1') { 'automatic repair of the store started' } else { 'store check started (DISM)' } }
            1014 { 'store check or repair ended' }
            1015 { 'store check or repair result' }
            default { "Setup $($ev.Id)" }
        }
        Add-Event $ev.TimeCreated "$($what): $first"
    }

    $sorted = @($events | Sort-Object Time, Seq)
    $omitted = [Math]::Max(0, $sorted.Count - $MaxLines)
    $shown = if ($omitted) { $sorted | Select-Object -Last $MaxLines } else { $sorted }
    $lastScavenge = $null
    $sbs = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\SideBySide' -ErrorAction SilentlyContinue
    if ($sbs -and $sbs.PSObject.Properties['LastSuccessfullScavenge']) {
        try { $lastScavenge = [datetime]::FromFileTime([long]$sbs.LastSuccessfullScavenge).ToString('yyyy-MM-dd HH:mm') } catch { }
    }
    $Ansible.Result = @{
        Since        = $sinceTime.ToString('yyyy-MM-dd HH:mm')
        Files        = @($files | ForEach-Object { $_.Name } | Select-Object -Unique)
        Skipped      = $skipped
        Lines        = @($shown | ForEach-Object { $_.Time.ToString('yyyy-MM-dd HH:mm:ss') + '  ' + $_.Text })
        Omitted      = $omitted
        LastScavenge = $lastScavenge
        Damaged      = $damaged
        DeepCleanups = @($cleanups | ForEach-Object {
            @{
                Start    = $_.Start.ToString('yyyy-MM-dd HH:mm:ss')
                End      = if ($_.End) { $_.End.ToString('yyyy-MM-dd HH:mm:ss') } else { $null }
                Pruned   = $_.Pruned
                Removed  = $_.Removed
                ByBuild  = $(
                    $h = @{}
                    foreach ($g in $_.Packages | Group-Object Build) {
                        $h[$g.Name] = @($g.Group | Group-Object Package | Sort-Object Name |
                            ForEach-Object { "$($_.Name) ($((@($_.Group.Action) | Select-Object -Unique) -join '+'))" })
                    }
                    $h)
            }
        })
    }
} finally {
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
}
