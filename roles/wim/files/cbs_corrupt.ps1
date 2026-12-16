# The versions of the components CBS.log names as corrupt, beside the host's build,
# and the image that may repair them. Pasted after the param() block of the scan and
# repair scripts with a file lookup of role_path ~ '/files/cbs_corrupt.ps1'.
#
# DISM repairs a component only from a copy of the very same version, and the version
# is in the component's name:
#   (p) CSI Payload Corrupt (n) amd64_microsoft-windows-controlcenter_31bf3856ad364e35_10.0.26100.1591_none_<hash>\ControlCenter.dll
# A damaged component older than the build may be missing from an image of the
# host's build. The 24H2 base (26100.1455-1742) is the known case: Windows' deep
# cleanup removes the checkpoint cumulative 26100.1742 and deletes files still
# referenced, which only the 26100.1742 image repairs (Windows Update does not serve
# them).

$WinWorkmanBaseBuild = 26100
$WinWorkmanBaseRevision = 1742

# The corrupt files in $Lines, once each: component, file and version (build.revision)
function Get-WinWorkmanCorruptFiles {
    param([string[]]$Lines)
    $seen = @{}
    foreach ($line in $Lines) {
        $m = [regex]::Match($line, 'CSI Payload Corrupt\s+\(\w\)\s+(?<component>[^\\\s]+)\\(?<file>[^\t\r\n]+)')
        if (-not $m.Success) { continue }
        $component = $m.Groups['component'].Value
        $file = $m.Groups['file'].Value.Trim()
        $key = "$component\$file"
        if ($seen.ContainsKey($key)) { continue }
        $v = [regex]::Match($component, '_\d+\.\d+\.(?<build>\d+)\.(?<revision>\d+)_')
        $seen[$key] = [pscustomobject]@{
            Component = $component
            File      = $file
            Version   = if ($v.Success) { "$($v.Groups['build'].Value).$($v.Groups['revision'].Value)" } else { $null }
        }
    }
    return @($seen.Values)
}

# The files RestoreHealth found no source for: a 'Missing replacement payload' line,
# with the corrupt file on the same line or on the one before it
function Get-WinWorkmanMissingPayloadFiles {
    param([string[]]$Lines)
    $missing = New-Object System.Collections.Generic.List[string]
    $last = $null
    foreach ($line in $Lines) {
        if ($line -match 'CSI Payload Corrupt\s+\(') { $last = $line }
        if ($line -match 'Missing replacement payload' -and $last) {
            $missing.Add($last)
            $last = $null
        }
    }
    return @(Get-WinWorkmanCorruptFiles -Lines $missing.ToArray())
}

# Versions (build.revision -> number of files), whether some are older than the host's
# build (compared by revision: 24H2, 25H2 and 26H2 share it, the component build stays
# 26100) and the source suggested, with a sentence for the message. Not a certainty:
# the role does not know the images in the storage.
function Get-WinWorkmanCorruptSummary {
    param([object[]]$Files)
    $current = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $hostBuild = "$($current.CurrentBuildNumber).$($current.UBR)"
    $hostRevision = [int]$current.UBR

    $versions = [ordered]@{}
    $known = @($Files | Where-Object { $_.Version })
    foreach ($group in @($known | Group-Object Version | Sort-Object { [version]$_.Name })) {
        $versions[$group.Name] = $group.Count
    }
    $older = @($versions.Keys | Where-Object { [int]($_ -split '\.')[1] -lt $hostRevision })
    $base = @($versions.Keys | Where-Object {
        $parts = $_ -split '\.'
        [int]$parts[0] -eq $WinWorkmanBaseBuild -and [int]$parts[1] -le $WinWorkmanBaseRevision
    })
    $baseSource = "$WinWorkmanBaseBuild.$WinWorkmanBaseRevision"

    $suggested = $null
    if ($base.Count -gt 0 -and $base.Count -eq $versions.Count) {
        $suggested = $baseSource
    } elseif ($base.Count -gt 0) {
        $suggested = "$hostBuild, then $baseSource"
    } elseif ($versions.Count -gt 0 -and $older.Count -eq 0) {
        $suggested = $hostBuild
    }

    $text = ''
    if ($older.Count -gt 0) {
        $olderFiles = ($older | ForEach-Object { $versions[$_] } | Measure-Object -Sum).Sum
        $text = " $olderFiles files of components older than the build $hostBuild ($($older -join ', ')): an image of the host's build may not repair them."
    } elseif ($versions.Count -gt 0) {
        $text = " Components at $($versions.Keys -join ', '), host $hostBuild."
    }
    if ($suggested) {
        $text += " Suggested source: $suggested."
    }

    return @{
        Versions        = $versions
        HostBuild       = $hostBuild
        OlderThanBuild  = ($older.Count -gt 0)
        SuggestedSource = $suggested
        Text            = $text
    }
}
