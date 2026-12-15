# Load and unload a user's NTUSER.DAT for a win_powershell script. Roles paste it
# after their param() block with a file lookup of
# role_path ~ '/../pkg_utils/files/hive.ps1' (see scoobe/tasks/scoobe_profiles.yaml).
#
# A hive left loaded keeps NTUSER.DAT open: at the next logon its user gets a
# temporary profile, until the host restarts. So the unload retries while the
# script's own handles close, a hive left by an earlier run under the same name
# is unloaded before loading, and a caller that cannot unload must fail and say so.

# reg.exe writes to stderr when a hive is in use, which Windows PowerShell turns
# into a terminating error under 'Stop': run it under 'Continue' and judge it by
# its exit code alone.
function Invoke-WinWorkmanReg {
    $ErrorActionPreference = 'Continue'
    $out = & reg.exe @args 2>&1
    [pscustomobject]@{
        Ok     = ($LASTEXITCODE -eq 0)
        Output = (@($out | ForEach-Object { "$_" }) -join ' ').Trim()
    }
}

function Get-WinWorkmanHivePath {
    param([ValidateSet('HKU', 'HKLM')][string]$Root, [string]$Name)
    if ($Root -eq 'HKU') { "Registry::HKEY_USERS\$Name" } else { "Registry::HKEY_LOCAL_MACHINE\$Name" }
}

# Unload $Root\$Name; $true once it is gone.
function Dismount-WinWorkmanHive {
    param([ValidateSet('HKU', 'HKLM')][string]$Root, [string]$Name)
    for ($i = 0; $i -lt 10; $i++) {
        [gc]::Collect()
        [gc]::WaitForPendingFinalizers()
        if ((Invoke-WinWorkmanReg unload "$Root\$Name").Ok) { return $true }
        Start-Sleep -Milliseconds 500
    }
    -not (Test-Path -LiteralPath (Get-WinWorkmanHivePath $Root $Name))
}

# Load $Path at $Root\$Name; $true when loaded. A hive already there under that
# name (an earlier run that could not unload it) is unloaded first.
function Mount-WinWorkmanHive {
    param([ValidateSet('HKU', 'HKLM')][string]$Root, [string]$Name, [string]$Path)
    if (Test-Path -LiteralPath (Get-WinWorkmanHivePath $Root $Name)) {
        if (-not (Dismount-WinWorkmanHive $Root $Name)) { return $false }
    }
    (Invoke-WinWorkmanReg load "$Root\$Name" $Path).Ok
}

# The message of a caller that could not unload: what is left and what to do.
function Get-WinWorkmanHiveLeftMessage {
    param([string[]]$Left)
    'Hive still loaded, the user would get a temporary profile at the next logon: ' +
        ($Left -join ', ') + '. Restart the host before that user logs on.'
}
