# Runs as SYSTEM in a scheduled task: downloads the UUP set of a build from
# Microsoft by the list of UUP dump, then has its converter make install.wim with
# the updates integrated. Writes status.json; build.log tells what happened.
param([string]$Root)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Set-Location -LiteralPath $Root
$job = Get-Content -Raw -LiteralPath "$Root\job.json" | ConvertFrom-Json

function Log([string]$Text) { "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $Text" | Add-Content -LiteralPath "$Root\build.log" }
function Set-Status([string]$State, [string]$Message) {
  @{ state = $State; message = $Message } | ConvertTo-Json -Compress | Set-Content -LiteralPath "$Root\status.tmp" -Encoding ascii
  Move-Item -LiteralPath "$Root\status.tmp" -Destination "$Root\status.json" -Force
}
function Get-Api([string]$Query) {
  # The API answers WU_REQUEST_FAILED now and then
  foreach ($n in 1..6) {
    try {
      $r = (Invoke-RestMethod -UseBasicParsing -TimeoutSec 120 "$($job.api)/$Query").response
      if (-not $r.error) { return $r }
      Log "api: $($r.error)"
    } catch { Log "api: $($_.Exception.Message)" }
    Start-Sleep -Seconds (15 * $n)
  }
  throw "no answer from $($job.api)"
}
function Find-Update {
  if ($job.uuid) { return $job.uuid }
  $r = Get-Api "listid.php?search=$($job.build)&sortByDate=1"
  $found = @($r.builds.PSObject.Properties | ForEach-Object { $_.Value } | Where-Object {
      $_.build -eq $job.build -and $_.arch -eq 'amd64' -and $_.title -match '^Windows 1[01], version ' })
  if ($found.Count -ne 1) {
    throw "$($found.Count) updates of build $($job.build), set win_workman_uup_wim_uuid: $(($found | ForEach-Object { "$($_.uuid) ($($_.title))" }) -join ', ')"
  }
  $found[0].uuid
}
function Get-List([string]$Uuid) {
  $r = Get-Api "get.php?id=$Uuid&lang=$($job.lang)&edition=$($job.edition)"
  if ($r.build -ne $job.build) { throw "$Uuid is build $($r.build), not $($job.build)" }
  $n = 0
  foreach ($f in $r.files.PSObject.Properties) {
    if ($f.Name -notmatch '^[\w\-~+()][\w.\-~+() ]*$') { throw "bad name of a file: $($f.Name)" }
    if (([uri]$f.Value.url).Host -notmatch '(^|\.)dl\.delivery\.mp\.microsoft\.com$' -or $f.Value.url -match '["\s]') { throw "not an address of Microsoft: $($f.Value.url)" }
    if ($f.Value.sha256 -notmatch '^[0-9a-f]{64}$') { throw "no sha256 for $($f.Name)" }
    $n++
  }
  if (-not $n) { throw "no files for $Uuid $($job.lang) $($job.edition)" }
  $r
}
function Test-Digest([string]$Path, [string]$Sha256) {
  (Test-Path -LiteralPath $Path) -and ((Get-FileHash -LiteralPath $Path).Hash -eq $Sha256)
}

try {
  Set-Status 'running' 'list'
  $uuid = Find-Update
  $list = Get-List $uuid
  $files = @($list.files.PSObject.Properties | Where-Object { $_.Name -notmatch '\.(appx|msix)(bundle)?$' })
  $size = ($files | ForEach-Object { [long]$_.Value.size } | Measure-Object -Sum).Sum
  Log "$uuid build $($list.build): $($files.Count) files, $([math]::Round($size / 1GB, 2)) GB"

  $conv = "$Root\conv"
  New-Item -ItemType Directory -Path "$conv\UUPs" -Force | Out-Null
  $archive = "$Root\conv.7z"
  if (-not (Test-Digest $archive $job.converter_sha256)) {
    Invoke-WebRequest -UseBasicParsing -TimeoutSec 300 $job.converter_url -OutFile $archive
    if (-not (Test-Digest $archive $job.converter_sha256)) { throw 'the converter has not the digest expected' }
  }
  & "$env:SystemRoot\System32\tar.exe" -xf $archive -C $conv
  if ($LASTEXITCODE) { throw "tar exited with $LASTEXITCODE" }

  # The addresses expire some 12 minutes after the list, which a set of 8 GB
  # outlasts: list again, go on from where the file was.
  Set-Status 'running' 'download'
  foreach ($f in $files) {
    $out = "$conv\UUPs\$($f.Name)"
    $sum = $f.Value.sha256
    if (Test-Digest $out $sum) { continue }
    $ok = $false
    foreach ($n in 1..6) {
      $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
      if ($n -gt 1 -or [long]$list.files.($f.Name).expire -lt $now + 120) { $list = Get-List $uuid }
      if ($list.files.($f.Name).sha256 -ne $sum) { throw "the digest of $($f.Name) changed between two lists" }
      # An argument array, not Start-Process -ArgumentList, which joins with spaces
      $ErrorActionPreference = 'Continue'
      & "$env:SystemRoot\System32\curl.exe" -sS -f -L --proto '=http,https' -C - -o $out $list.files.($f.Name).url 2>> "$Root\curl.err"
      $rc = $LASTEXITCODE
      $ErrorActionPreference = 'Stop'
      if (Test-Digest $out $sum) { $ok = $true; break }
      Log "curl $rc $($f.Name)"
      if ($rc -in 0, 33) { Remove-Item -LiteralPath $out -ErrorAction SilentlyContinue }
    }
    if (-not $ok) { throw "not downloaded: $($f.Name)" }
  }
  # The converter takes what is in the folder: nothing but the list
  $names = $files | ForEach-Object { $_.Name }
  Get-ChildItem -LiteralPath "$conv\UUPs" -Force | Where-Object { $_.Name -notin $names } | Remove-Item -Recurse -Force
  Log 'downloaded and verified'

  $ini = "$conv\ConvertConfig.ini"
  $text = Get-Content -LiteralPath $ini
  # 3: install.wim alone. Cleanup would drop the superseded components.
  foreach ($set in @{ AutoStart = 3; AddUpdates = 1; Cleanup = 0; AutoExit = 1; SkipApps = 1; SkipEdge = 1; SkipWinRE = 1 }.GetEnumerator()) {
    if (-not ($text -match "^$($set.Key)\s*=")) { throw "ConvertConfig.ini has no $($set.Key)" }
    $text = $text -replace "^$($set.Key)\s*=.*", "$($set.Key)=$($set.Value)"
  }
  Set-Content -LiteralPath $ini -Value $text -Encoding ascii
  Remove-Item -LiteralPath "$conv\install.wim" -ErrorAction SilentlyContinue

  Set-Status 'running' 'convert'
  Log 'convert: start'
  $p = Start-Process cmd.exe -ArgumentList '/d', '/c', "convert-UUP.cmd > ..\convert.log 2>&1 < nul" -WorkingDirectory $conv -WindowStyle Hidden -PassThru
  $null = $p.Handle
  $p.WaitForExit()
  Log "convert: exit $($p.ExitCode)"
  # Its exit code is no verdict: the image is read
  $wim = "$conv\install.wim"
  if (-not (Test-Path -LiteralPath $wim)) { throw 'the converter made no install.wim: read convert.log' }
  $image = @(Get-WindowsImage -ImagePath $wim)
  if ($image.Count -ne 1) { throw "install.wim holds $($image.Count) images, not 1" }
  $image = Get-WindowsImage -ImagePath $wim -Index 1
  if ($image.Version -ne "10.0.$($job.build)") { throw "install.wim is $($image.Version), not 10.0.$($job.build): the updates are not all in" }
  if (@($image.Languages) -notcontains $job.lang) { throw "install.wim has the languages $($image.Languages), not $($job.lang)" }
  @{
    name = $image.ImageName; edition = $image.EditionId; version = $image.Version
    sha256 = (Get-FileHash -LiteralPath $wim).Hash.ToLower(); size = (Get-Item -LiteralPath $wim).Length; uuid = $uuid
  } | ConvertTo-Json | Set-Content -LiteralPath "$Root\image.json" -Encoding ascii
  Log 'done'
  Set-Status 'done' "$($image.ImageName) $($image.Version)"
} catch {
  Log "FAILED $($_.Exception.Message)"
  Set-Status 'failed' $_.Exception.Message
}
