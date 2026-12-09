# Read-only state of component servicing: see tasks/servicing_state.yaml.
param([int]$TiWorkerMinAge = 120, [int]$CbsQuietMinutes = 5)

$Ansible.Changed = $false
$now = Get-Date
$reasons = @()
$since = $null

$boot = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime
$events = @(Get-WinEvent -FilterHashtable @{ LogName = 'Setup'; Id = 1013, 1014; StartTime = $boot } -ErrorAction SilentlyContinue |
    Sort-Object TimeCreated)
$repair = $events | Where-Object { $_.Id -eq 1013 -and "$($_.Properties[1].Value)" -eq '1' } | Select-Object -Last 1
if ($repair -and -not ($events | Where-Object { $_.Id -eq 1014 -and $_.TimeCreated -gt $repair.TimeCreated })) {
    $reasons += "automatic repair of the component store since $($repair.TimeCreated.ToString('yyyy-MM-dd HH:mm'))"
    $since = $repair.TimeCreated
}

$cbs = Get-Item -LiteralPath (Join-Path $env:windir 'Logs\CBS\CBS.log') -ErrorAction SilentlyContinue
$tiWorker = Get-Process -Name TiWorker -ErrorAction SilentlyContinue | Sort-Object StartTime | Select-Object -First 1
if ($tiWorker -and ($now - $tiWorker.StartTime).TotalSeconds -gt $TiWorkerMinAge -and
    $cbs -and ($now - $cbs.LastWriteTime).TotalMinutes -lt $CbsQuietMinutes) {
    $reasons += "servicing session (TiWorker) since $($tiWorker.StartTime.ToString('yyyy-MM-dd HH:mm'))"
    if (-not $since -or $tiWorker.StartTime -lt $since) { $since = $tiWorker.StartTime }
}

foreach ($process in @(Get-Process -Name dism, DismHost, sfc -ErrorAction SilentlyContinue | Sort-Object StartTime)) {
    $reasons += "$($process.Name).exe running since $($process.StartTime.ToString('yyyy-MM-dd HH:mm'))"
    if (-not $since -or $process.StartTime -lt $since) { $since = $process.StartTime }
}

$rebootPending = @()
if (Test-Path -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') {
    $rebootPending += 'CBS RebootPending'
}
if (Test-Path -LiteralPath (Join-Path $env:windir 'WinSxS\pending.xml')) {
    $rebootPending += 'WinSxS pending.xml'
}

$Ansible.Result = @{
    busy           = ($reasons.Count -gt 0)
    reasons        = $reasons
    since          = if ($since) { $since.ToString('s') } else { '' }
    reboot_pending = $rebootPending
}
