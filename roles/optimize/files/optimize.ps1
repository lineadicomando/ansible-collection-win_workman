# Optimizes one volume unless Windows is already optimizing it: see tasks/act_on.yaml.
param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[A-Z]$')]
    [string]$DriveLetter,
    [bool]$Defrag = $false,
    # skip | wait | fail: what to do with a busy volume (wait: the caller has waited)
    [string]$WhenBusy = 'skip',
    # Only read whether the volume is busy (the wait of tasks/act_on.yaml)
    [bool]$CheckOnly = $false
)

$Ansible.Changed = $false
$drive = "${DriveLetter}:"

# Signals of an optimization Windows runs itself, read only: the scheduled task of the
# automatic maintenance, and defrag.exe processes (which that task starts, as a user's
# defrag would). Optimize-Volume goes through defragsvc and starts no defrag.exe, so a
# process is never ours. A defrag.exe with -c (/C) works on every volume; otherwise on
# the volumes named in its command line. Defrag events are not read: their text is
# localised, and a 258 may be an analysis only.
function Get-BusyState {
    $reasons = @()
    $since = $null
    $task = Get-ScheduledTask -TaskPath '\Microsoft\Windows\Defrag\' -TaskName 'ScheduledDefrag' -ErrorAction SilentlyContinue
    if ($task -and $task.State -eq 'Running') {
        $info = $task | Get-ScheduledTaskInfo -ErrorAction SilentlyContinue
        $taskSince = if ($info -and $info.LastRunTime) { $info.LastRunTime } else { $null }
        $reasons += 'ScheduledDefrag' + $(if ($taskSince) { ' since ' + $taskSince.ToString('HH:mm') } else { '' })
        $since = $taskSince
    }
    foreach ($p in @(Get-CimInstance -ClassName Win32_Process -Filter "Name = 'defrag.exe'" -ErrorAction SilentlyContinue)) {
        $tokens = @("$($p.CommandLine)" -split '\s+' | Select-Object -Skip 1)
        $all = @($tokens | Where-Object { $_ -match '^[-/][cC]$' }).Count -gt 0
        $named = @($tokens | Where-Object { $_ -match '^([A-Za-z]):\\?$' -and $Matches[1].ToUpper() -eq $DriveLetter }).Count -gt 0
        if ($all -or $named) {
            $reasons += 'defrag.exe PID {0} since {1} ({2})' -f $p.ProcessId, $p.CreationDate.ToString('HH:mm'), ("$($p.CommandLine)".Trim() -replace '^"?[^"]*\\defrag\.exe"?\s*', 'defrag ')
            if (-not $since -or $p.CreationDate -lt $since) { $since = $p.CreationDate }
        }
    }
    [pscustomobject]@{
        Busy    = $reasons.Count -gt 0
        Reasons = $reasons
        Since   = if ($since) { $since.ToString('yyyy-MM-dd HH:mm:ss') } else { $null }
    }
}

$state = Get-BusyState
$result = [ordered]@{
    Drive   = $drive
    Action  = ''
    Busy    = $state.Busy
    Reasons = @($state.Reasons)
    Since   = $state.Since
    Output  = @()
    Error   = $null
}
function Set-Busy($s, [string]$when) {
    $result.Busy = $true
    $result.Reasons = @($s.Reasons)
    $result.Since = $s.Since
    $why = "another optimization is already running ($($s.Reasons -join ', '))"
    if ($WhenBusy -eq 'fail') {
        $result.Action = 'failed'
        $result.Error = "$drive busy $($when): $why"
    } else {
        $result.Action = 'skipped'
        $result.Error = $null
        $result.Output = @("skipped $($when): $why")
    }
}

if ($CheckOnly) {
    $result.Action = 'checked'
} elseif ($state.Busy) {
    Set-Busy $state $(if ($WhenBusy -eq 'wait') { 'after the wait' } else { 'before the start' })
} else {
    try {
        $params = @{ DriveLetter = $DriveLetter; ErrorAction = 'Stop' }
        if ($Defrag) { $params.Defrag = $true }
        # Optimize-Volume reports what it did only on the verbose stream, progress
        # included: "<step>:  33% ..." lines by the hundred
        $output = Optimize-Volume @params -Verbose 4>&1 | ForEach-Object { "$_".Trim() } |
            Where-Object { $_ -and $_ -notmatch ':\s+\d+%\s' }
        $result.Action = 'optimized'
        $result.Output = @($output)
        $Ansible.Changed = $true
    } catch {
        # Windows may have started between the check and the call (seen: a task started
        # within the minute). Judged by the signals, not by the message (localised, and
        # the same failure showed both a generic "Failed" and "Another volume
        # optimization operation is currently in progress").
        # The code is the StorageWMI one of the CIM error data (43024: another
        # optimization in progress); the HRESULT of a CimException is a generic one
        $ex = $_.Exception
        $code = $_.FullyQualifiedErrorId -replace ',.*$', ''
        if ($ex.PSObject.Properties['ErrorData'] -and $ex.ErrorData) {
            $id = $ex.ErrorData.CimInstanceProperties['MessageID']
            if ($id -and $id.Value) { $code = "$($id.Value)" }
        }
        $text = (($ex.Message -split "`r?`n") | Where-Object { $_ -and $_ -notmatch '^Activity ID' }) -join ' '
        $message = "Optimize-Volume failed on drive ${drive} $($text.Trim()) ($code)"
        $after = Get-BusyState
        if ($after.Busy) {
            Set-Busy $after 'after a failed start'
            $result.Output += $message
        } else {
            $result.Action = 'failed'
            $result.Error = $message
        }
    }
}
$Ansible.Result = $result
