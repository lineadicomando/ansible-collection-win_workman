# Runs veyon-cli and tells whether the command worked. Inlined by the veyon tasks
# with lookup('file', ...).
#
# The exit code cannot say: veyon-cli 4.10.0 and 4.11.5 (seen 2026-12-16 on a
# test VM, from SSH) crash on exit with 0xC0000005 after every command, the
# successful ones included. A command that acts prints a status as its last
# line, [OK] or a localised failure ([FALLITO], [FAILED]); a query prints only
# its result. So: Ok when the last line is [OK], or when no bracketed status
# ends the output (a query) and the exit code is 0 or the crash code. Qt
# warnings (DPI awareness) and the PowerShell wrapping of stderr lines are
# dropped from Lines; table borders (+----) of networkobjects dump are kept.
function Invoke-VeyonCli {
  param([Parameter(Mandatory = $true)] [string]$Cli, [string[]]$CliArgs = @())
  $global:LASTEXITCODE = 0
  $prev = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  try { $out = @(& $Cli @CliArgs 2>&1 | ForEach-Object { "$_" }) }
  finally { $ErrorActionPreference = $prev }
  $code = $LASTEXITCODE
  $lines = @($out | ForEach-Object { $_ -split "`r?`n" } |
    Where-Object { $_ -notmatch 'qt\.qpa|DPI awareness|DPI_AWARENESS|qt\.conf|highdpi' -and
                   $_ -notmatch '^(In riga|At line|\+\s|\s+CategoryInfo|\s+FullyQualifiedErrorId|veyon-cli(\.exe)? : )' })
  $last = [string](@($lines | Where-Object { $_.Trim() }) | Select-Object -Last 1)
  $last = $last.Trim()
  $ok = ($last -eq '[OK]') -or
        (($code -in @(0, -1073741819)) -and ($last -notmatch '^\[[^\]]+\]$'))
  [pscustomobject]@{ Ok = $ok; Code = $code; Lines = $lines; Text = ($lines -join ' ').Trim() }
}
