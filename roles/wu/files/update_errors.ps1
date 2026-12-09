# The error code Windows logged for each update of $Ids since $Since: the last
# WindowsUpdateClient event 20 (install failed) or 31 (download failed) in the
# System log. win_updates reports 0 when WUA refused the whole install call
# (0x80240016, another install in progress): the per-update result is empty,
# and the event is the only place the code is written. Fields are read by
# name: event 31 has two templates with a different order.
param(
    [Parameter(Mandatory = $true)][string]$Since,
    [string[]]$Ids = @()
)

$Ansible.Changed = $false
$start = [datetime]::ParseExact($Since, 'yyyy-MM-ddTHH:mm:ss', [Globalization.CultureInfo]::InvariantCulture)
$wanted = @($Ids | ForEach-Object { "$_".Trim('{}').ToLowerInvariant() })
$codes = @{}

$events = @(Get-WinEvent -FilterHashtable @{
        LogName      = 'System'
        ProviderName = 'Microsoft-Windows-WindowsUpdateClient'
        Id           = 20, 31
        StartTime    = $start
    } -ErrorAction SilentlyContinue | Sort-Object TimeCreated)

foreach ($event in $events) {
    $data = @{}
    foreach ($field in ([xml]$event.ToXml()).Event.EventData.Data) {
        $data[$field.Name] = "$($field.'#text')"
    }
    $id = "$($data['updateGuid'])".Trim('{}').ToLowerInvariant()
    if (-not $id -or ($wanted.Count -gt 0 -and $wanted -notcontains $id) -or -not $data['errorCode']) {
        continue
    }
    # Later events replace earlier ones: the last attempt is the one that counts
    $codes[$id] = @{
        hresult = [Convert]::ToInt64($data['errorCode'], 16)
        stage   = if ($event.Id -eq 31) { 'download' } else { 'install' }
        time    = $event.TimeCreated.ToString('s')
    }
}

$Ansible.Result = $codes
