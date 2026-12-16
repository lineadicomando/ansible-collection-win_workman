# Downloads the updates of one wu-run round before the engine installs them, and
# ends a download that has stopped moving.
#
# A download through the Windows Update Agent has no timeout: its network calls
# run with No-Progress-Timeout 4294967295 (WindowsUpdate.log), and when the
# connection drops halfway Delivery Optimization keeps its jobs Downloading or
# Paused with no error. Neither win_updates nor the optional engine (a plain
# Download() call) returns, and the run waits for ever. Here the download runs
# in a child process while this one watches the bytes Delivery Optimization
# moved and the size of SoftwareDistribution\Download: when neither changes for
# $StallTimeout seconds the child is stopped, and the round fails with
# 0x80072EE2 (ERROR_WINHTTP_TIMEOUT), a code of the download family that
# run_retry.yaml tries again.
#
# The selection mirrors the engine of the round, so that the engine finds its
# updates already downloaded and only installs them:
# - installation (win_updates): 'IsInstalled=0', a category of any kind in
#   $Categories, BrowseOnly dropped when $SkipOptional;
# - optional (run_optional.yaml): DeploymentAction 'OptionalInstallation', a
#   classification in $Categories.
# An update one selects and the other does not is downloaded by the engine as
# before, without the watch.
#
# The search is not timed: it fails on its own when Windows Update cannot be
# reached (0x80240438).
#
# Result, shaped like a win_updates result: updates (id -> entry, with
# failure_hresult_code and failure_msg when an update did not download), msg,
# stalled, selected, downloaded. $Ansible.Failed when an update did not
# download, so that run_round.yaml rescues the round.
param(
    [Parameter(Mandatory = $true)][ValidateSet('installation', 'optional')][string]$Source,
    [string[]]$Categories = @(),
    [bool]$SkipOptional = $false,
    [int]$StallTimeout = 900,
    [int]$Interval = 15
)

$Ansible.Changed = $false
$work = Join-Path $env:SystemRoot ('Temp\win_workman_wu_download_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work -Force | Out-Null
$inFile = Join-Path $work 'in.json'
$selectedFile = Join-Path $work 'selected.json'
$outFile = Join-Path $work 'out.json'

@{
    Query           = if ($Source -eq 'optional') {
        "IsInstalled=0 and IsHidden=0 and DeploymentAction='OptionalInstallation'"
    } else { 'IsInstalled=0 and IsHidden=0' }
    Categories      = @($Categories)
    SkipOptional    = $SkipOptional
    Classifications = ($Source -eq 'optional')
    Selected        = $selectedFile
    Out             = $outFile
} | ConvertTo-Json | Set-Content -LiteralPath $inFile -Encoding UTF8

# The child: search, write the selection, download, write the per-update results.
$child = @'
$ErrorActionPreference = 'Stop'
$p = Get-Content -LiteralPath '@IN@' -Raw | ConvertFrom-Json
function Write-Json($Value, $Path) {
    ConvertTo-Json -InputObject $Value -Depth 4 | Set-Content -LiteralPath "$Path.tmp" -Encoding UTF8
    Move-Item -LiteralPath "$Path.tmp" -Destination $Path -Force
}
try {
    $session = New-Object -ComObject Microsoft.Update.Session
    $session.ClientApplicationID = 'win_workman wu-run'
    $found = $session.CreateUpdateSearcher().Search($p.Query).Updates
    $coll = New-Object -ComObject Microsoft.Update.UpdateColl
    $selected = @()
    foreach ($u in $found) {
        $cats = @($u.Categories | Where-Object { -not $p.Classifications -or $_.Type -eq 'UpdateClassification' } |
                ForEach-Object { [string]$_.Name })
        if (@($cats | Where-Object { $p.Categories -contains $_ }).Count -eq 0) { continue }
        if ($p.SkipOptional -and $u.BrowseOnly) { continue }
        if ($u.IsDownloaded) { continue }
        if (-not $u.EulaAccepted) { $u.AcceptEula() }
        [void]$coll.Add($u)
        $selected += @{
            id         = [string]$u.Identity.UpdateID
            title      = [string]$u.Title
            kb         = @($u.KBArticleIDs | ForEach-Object { [string]$_ })
            categories = @($u.Categories | ForEach-Object { [string]$_.Name })
        }
    }
    Write-Json @($selected) $p.Selected
    $results = @{}
    if ($coll.Count -gt 0) {
        $downloader = $session.CreateUpdateDownloader()
        $downloader.Updates = $coll
        $r = $downloader.Download()
        for ($i = 0; $i -lt $coll.Count; $i++) {
            $results[[string]$coll.Item($i).Identity.UpdateID] = @{
                downloaded = [bool]$coll.Item($i).IsDownloaded
                hresult    = [int64]$r.GetUpdateResult($i).HResult
            }
        }
    }
    Write-Json @{ results = $results } $p.Out
} catch {
    Write-Json @{ error = "$($_.Exception.Message)"; hresult = [int64]$_.Exception.HResult } $p.Out
}
'@.Replace('@IN@', $inFile)

# HRESULTs come signed from COM; the rest of the role compares them unsigned.
function ConvertTo-HResult([int64]$Value) {
    if ($Value -lt 0) { $Value + 4294967296 } else { $Value }
}
# 0x80072EE2, ERROR_WINHTTP_TIMEOUT: a hex literal would be a negative Int32 in 5.1
$stallCode = [int64]2147954402

# What a download in progress moves: the bytes of the Delivery Optimization
# jobs, and the files WUA writes (the ones it fetches without DO as well).
function Get-DownloadMark {
    $bytes = 0
    foreach ($job in @(Get-DeliveryOptimizationStatus -ErrorAction SilentlyContinue)) {
        $bytes += [int64]$job.BytesFromHttp + [int64]$job.BytesFromPeers + [int64]$job.BytesFromCacheServer
    }
    $size = (Get-ChildItem -LiteralPath (Join-Path $env:SystemRoot 'SoftwareDistribution\Download') -Recurse -File -Force -ErrorAction SilentlyContinue |
            Measure-Object -Property Length -Sum).Sum
    "$bytes/$size"
}

$encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($child))
$proc = Start-Process -FilePath (Join-Path $PSHOME 'powershell.exe') -PassThru -WindowStyle Hidden `
    -ArgumentList '-NoProfile', '-NonInteractive', '-EncodedCommand', $encoded

$stalled = $false
$mark = $null
$lastMove = $null
while (-not $proc.HasExited) {
    Start-Sleep -Seconds $Interval
    # The watch starts with the download: the search moves no bytes
    if (-not (Test-Path -LiteralPath $selectedFile)) { continue }
    $now = Get-Date
    $current = Get-DownloadMark
    if ($current -ne $mark) {
        $mark = $current
        $lastMove = $now
    } elseif (($now - $lastMove).TotalSeconds -ge $StallTimeout) {
        $stalled = $true
        # The agent drops the download call of a caller that is gone
        Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
        $proc.WaitForExit(30000) | Out-Null
        break
    }
}

# Assigned before @(): in 5.1 ConvertFrom-Json emits a JSON array as one object
$selected = @()
if (Test-Path -LiteralPath $selectedFile) {
    $parsed = Get-Content -LiteralPath $selectedFile -Raw | ConvertFrom-Json
    if ($parsed) { $selected = @($parsed) }
}
$out = $null
if (Test-Path -LiteralPath $outFile) {
    $out = Get-Content -LiteralPath $outFile -Raw | ConvertFrom-Json
}
Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue

$updates = @{}
$failed = 0
foreach ($s in $selected) {
    $entry = @{
        id         = $s.id
        title      = $s.title
        kb         = @($s.kb)
        categories = @($s.categories)
        downloaded = $false
        installed  = $false
    }
    $r = if ($out -and $out.results) { $out.results.($s.id) } else { $null }
    if ($r -and $r.downloaded) {
        $entry.downloaded = $true
    } else {
        $failed++
        if ($stalled) {
            $entry.failure_hresult_code = $stallCode
            $entry.failure_msg = "download stalled: no progress for $StallTimeout s"
        } elseif ($r) {
            $entry.failure_hresult_code = ConvertTo-HResult $r.hresult
            $entry.failure_msg = 'download failed'
        } elseif ($out -and $out.error) {
            $entry.failure_hresult_code = ConvertTo-HResult $out.hresult
            $entry.failure_msg = "download failed: $($out.error)"
        } else {
            $entry.failure_hresult_code = 0
            $entry.failure_msg = 'download failed: no result from the download process'
        }
    }
    $updates[$s.id] = $entry
}

$msg = if ($stalled) {
    "Download made no progress for $StallTimeout s and was stopped (ERROR_WINHTTP_TIMEOUT 0x80072EE2)"
} elseif ($failed -gt 0) {
    "Failed to download $failed update(s) before installing"
} elseif ($out -and $out.error -and $selected.Count -eq 0) {
    # The search itself failed: left to the engine, which reports it as before
    "Search before the download failed: $($out.error)"
} else {
    "Downloaded $($selected.Count) update(s)"
}

$Ansible.Changed = $selected.Count -gt $failed
$Ansible.Failed = $failed -gt 0
$Ansible.Result = @{
    msg        = $msg
    stalled    = $stalled
    selected   = $selected.Count
    downloaded = $selected.Count - $failed
    updates    = $updates
}
