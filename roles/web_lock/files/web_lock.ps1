# web_lock: block every outbound connection except to the allowed addresses.
#
# One outbound Block rule whose remote addresses are the complement of the allowed
# ones. A Block rule wins over any Allow rule, so the rules other software has added
# (or a student could add, being no administrator) do not open a way out; and it
# names addresses, not programs, so a portable program (Tor Browser with its bridges:
# obfs4 and webtunnel on 443, snowflake over WebRTC to changing peers, meek through a
# CDN) has nowhere to connect to. The firewall is enabled on every profile while
# locked, or the rule would not apply on a profile that has it off.
#
# Turning a profile on could also cut what comes in, if the inbound rules of sshd or
# Veyon do not cover that profile: the way back (web_lock-off over SSH) and the
# teacher's control would go. So while locked the role also allows, inbound, the
# port of sshd from anywhere (the controller may be a laptop that moves), and the
# ports of $Inbound (Veyon by default). These rules are created before any profile
# is turned on. Replies to an accepted inbound connection are not new outbound
# connections: the Block rule does not touch them, wherever the controller is.
#
# On Wi-Fi, Windows' connectivity test (NCSI) fails once the Internet is cut, the
# network is marked "No Internet" and WLAN AutoConfig moves to another known
# network: another address, out of Ansible's reach. With $PinWifi, while locked the
# host may only join the network it is on (netsh wlan filters: one allow for its
# SSID, then denyall). The SSID is saved first, so 'off' can remove the filters; a
# pin that fails takes itself back before anything else has changed.
#
# Run by win_powershell (parameters, $Ansible) with the action as a parameter:
# on, off, status. The state saved by 'on' is under $StateKey: the Enabled setting of
# each profile in the local store, and Saved=1, written last.
param(
    [Parameter(Mandatory)][ValidateSet('on', 'off', 'status')][string]$Action,
    [string[]]$Allow = @(),
    [string[]]$Deny = @(),
    [bool]$AutoSubnet = $true,
    [bool]$PinWifi = $true,
    [string]$HostAddress = '',
    # Port Ansible connects to when it is not SSH (WinRM, PSRP): kept open inbound
    [string]$ManagementPort = '',
    # @{name; port; protocol = TCP; from = lab}, from 'lab', 'any' or addresses (checked by the role)
    [object[]]$Inbound = @(),
    [string]$RuleName = 'win_workman-web_lock-out',
    [string]$RuleGroup = 'win_workman web_lock',
    [string]$StateKey = 'HKLM:\SOFTWARE\Ansible\WebLock'
)
$ErrorActionPreference = 'Stop'
$Ansible.Changed = $false
$profiles = 'Domain', 'Private', 'Public'

# --- Address arithmetic: IPv4 and IPv6 as BigInteger over their own space ---------

function ConvertTo-Number([System.Net.IPAddress]$Ip) {
    $bytes = $Ip.GetAddressBytes()
    [array]::Reverse($bytes)
    # A trailing zero byte keeps the number positive
    [System.Numerics.BigInteger]::new([byte[]]($bytes + [byte]0))
}

function ConvertTo-Address([System.Numerics.BigInteger]$Number, [int]$Family) {
    $size = if ($Family -eq 4) { 4 } else { 16 }
    $raw = $Number.ToByteArray()
    $bytes = [byte[]]::new($size)
    [array]::Copy($raw, $bytes, [Math]::Min($raw.Length, $size))
    [array]::Reverse($bytes)
    ([System.Net.IPAddress]::new($bytes)).ToString()
}

function Get-Family([System.Net.IPAddress]$Ip) {
    if ($Ip.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetwork) { 4 } else { 6 }
}

# An address, a.b.c.d/n or a-b, IPv4 or IPv6, to @{Family; Start; End}
function ConvertTo-Range([string]$Text) {
    $t = $Text.Trim()
    $ip = $null
    if ($t -match '^(.+)-(.+)$') {
        $a = $null; $b = $null
        if (-not ([System.Net.IPAddress]::TryParse($Matches[1], [ref]$a) -and
                  [System.Net.IPAddress]::TryParse($Matches[2], [ref]$b))) {
            throw "Not an address range: '$Text'"
        }
        if ((Get-Family $a) -ne (Get-Family $b)) { throw "Range across families: '$Text'" }
        $s = ConvertTo-Number $a; $e = ConvertTo-Number $b
        if ($s -gt $e) { throw "Range ends before it starts: '$Text'" }
        return @{ Family = Get-Family $a; Start = $s; End = $e }
    }
    $prefix = -1
    if ($t -match '^(.+)/(\d+)$') { $t = $Matches[1]; $prefix = [int]$Matches[2] }
    if (-not [System.Net.IPAddress]::TryParse($t, [ref]$ip)) {
        throw "Not an IP address, network or range: '$Text' (names are not accepted)"
    }
    $family = Get-Family $ip
    $bits = if ($family -eq 4) { 32 } else { 128 }
    if ($prefix -lt 0) { $prefix = $bits }
    if ($prefix -gt $bits) { throw "Prefix too long: '$Text'" }
    $size = [System.Numerics.BigInteger]::Pow(2, $bits - $prefix)
    $start = [System.Numerics.BigInteger]::Multiply(
        [System.Numerics.BigInteger]::Divide((ConvertTo-Number $ip), $size), $size)
    @{ Family = $family; Start = $start; End = $start + $size - [System.Numerics.BigInteger]::One }
}

# Sorted, overlapping and adjacent ranges joined, one family (an array: callers wrap in @())
function Join-Range($Ranges) {
    $out = [System.Collections.Generic.List[hashtable]]::new()
    foreach ($r in @($Ranges | Sort-Object { $_.Start })) {
        if ($out.Count -gt 0 -and $r.Start -le $out[$out.Count - 1].End + 1) {
            if ($r.End -gt $out[$out.Count - 1].End) { $out[$out.Count - 1].End = $r.End }
        } else {
            $out.Add(@{ Family = $r.Family; Start = $r.Start; End = $r.End })
        }
    }
    $out.ToArray()
}

# What of 0..$Max is not in $Ranges (joined, sorted, one family)
function Get-Complement($Ranges, [System.Numerics.BigInteger]$Max, [int]$Family) {
    $out = [System.Collections.Generic.List[hashtable]]::new()
    $next = [System.Numerics.BigInteger]::Zero
    foreach ($r in $Ranges) {
        if ($r.Start -gt $next) { $out.Add(@{ Family = $Family; Start = $next; End = $r.Start - [System.Numerics.BigInteger]::One }) }
        $next = $r.End + [System.Numerics.BigInteger]::One
    }
    if ($next -le $Max) { $out.Add(@{ Family = $Family; Start = $next; End = $Max }) }
    $out.ToArray()
}

function Format-Range($Range) {
    $s = ConvertTo-Address $Range.Start $Range.Family
    if ($Range.Start -eq $Range.End) { return $s }
    '{0}-{1}' -f $s, (ConvertTo-Address $Range.End $Range.Family)
}

function Test-InRanges([string]$Address, $Ranges) {
    $ip = $null
    if (-not [System.Net.IPAddress]::TryParse($Address, [ref]$ip)) { return $false }
    $n = ConvertTo-Number $ip; $f = Get-Family $ip
    [bool]($Ranges | Where-Object { $_.Family -eq $f -and $n -ge $_.Start -and $n -le $_.End })
}

# --- State -------------------------------------------------------------------------

function Get-State {
    $rule = Get-NetFirewallRule -Name $RuleName -ErrorAction SilentlyContinue
    $active = Get-NetFirewallRule -Name $RuleName -PolicyStore ActiveStore -ErrorAction SilentlyContinue
    $saved = Get-ItemProperty -Path $StateKey -ErrorAction SilentlyContinue
    @{
        rule      = [bool]$rule
        active    = [bool]($active -and $active.Enabled -eq 'True')
        blocked   = if ($rule) { @(($rule | Get-NetFirewallAddressFilter).RemoteAddress) } else { @() }
        saved     = [bool]($saved -and $saved.Saved -eq 1)
        wifi_ssid = if ($saved -and $saved.WifiSsid) { [string]$saved.WifiSsid } else { $null }
        inbound   = @(Get-NetFirewallRule -Group $RuleGroup -Direction Inbound -ErrorAction SilentlyContinue |
                        ForEach-Object {
                            $pf = $_ | Get-NetFirewallPortFilter
                            '{0} {1}/{2} from {3}' -f ($_.Name -replace '^win_workman-web_lock-in-'), $pf.Protocol,
                                $pf.LocalPort, (@(($_ | Get-NetFirewallAddressFilter).RemoteAddress) -join ',') })
        profiles  = @(Get-NetFirewallProfile -PolicyStore ActiveStore | ForEach-Object {
                        @{ name = $_.Name; enabled = [string]$_.Enabled; outbound = [string]$_.DefaultOutboundAction } })
    }
}

# netsh with a raw command line (an SSID may hold spaces and quotes); fails on error
function Invoke-Netsh([string]$Arguments) {
    $psi = [System.Diagnostics.ProcessStartInfo]::new("$env:SystemRoot\System32\netsh.exe", $Arguments)
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $proc = [System.Diagnostics.Process]::Start($psi)
    $out = $proc.StandardOutput.ReadToEnd() + $proc.StandardError.ReadToEnd()
    $proc.WaitForExit()
    if ($proc.ExitCode -ne 0) { throw "netsh $Arguments failed ($($proc.ExitCode)): $out" }
    $out
}

# The filters 'on' added, by the SSID saved; a filter already gone is not an error
function Remove-WifiPin($Saved) {
    if (-not ($Saved -and $Saved.WifiSsid)) { return }
    $ssid = ([string]$Saved.WifiSsid) -replace '"', '\"'
    foreach ($a in 'wlan delete filter permission=denyall networktype=infrastructure',
                   "wlan delete filter permission=allow ssid=`"$ssid`" networktype=infrastructure") {
        try { Invoke-Netsh $a | Out-Null } catch { }
    }
    Remove-ItemProperty -Path $StateKey -Name WifiSsid -ErrorAction SilentlyContinue
    $Ansible.Changed = $true
}

# Create the rule, or replace it when it differs; $Ansible.Changed when it does
function Set-Rule([string]$Name, [string]$Display, [string]$Direction, [string]$RuleAction,
                  [string[]]$Remote, [string]$Port, [string]$Protocol = 'TCP') {
    $rule = Get-NetFirewallRule -Name $Name -ErrorAction SilentlyContinue
    if ($rule) {
        $current = @(($rule | Get-NetFirewallAddressFilter).RemoteAddress)
        $pf = $rule | Get-NetFirewallPortFilter
        $currentPort = [string]$pf.LocalPort
        $same = $rule.Enabled -eq 'True' -and [string]$rule.Action -eq $RuleAction -and
                [string]$rule.Direction -eq $Direction -and
                ($currentPort -eq $(if ($Port) { $Port } else { 'Any' })) -and
                (-not $Port -or [string]$pf.Protocol -eq $Protocol) -and
                -not (Compare-Object @($current | Sort-Object) @($Remote | Sort-Object))
        if ($same) { return }
        Remove-NetFirewallRule -Name $Name
    }
    $spec = @{
        Name = $Name; DisplayName = $Display; Group = $RuleGroup
        Description = 'Part of the web lock of win_workman. Removed by web_lock-off.'
        Direction = $Direction; Action = $RuleAction; Profile = 'Any'; RemoteAddress = $Remote
    }
    if ($Port) { $spec.Protocol = $Protocol; $spec.LocalPort = $Port }
    New-NetFirewallRule @spec | Out-Null
    $Ansible.Changed = $true
}

if ($Action -eq 'status') {
    $Ansible.Result = Get-State
    return
}

if ($Action -eq 'off') {
    $rules = @(Get-NetFirewallRule -Group $RuleGroup -ErrorAction SilentlyContinue)
    if ($rules) {
        $rules | Remove-NetFirewallRule
        $Ansible.Changed = $true
    }
    $saved = Get-ItemProperty -Path $StateKey -ErrorAction SilentlyContinue
    Remove-WifiPin $saved
    if ($saved -and $saved.Saved -eq 1) {
        foreach ($p in $profiles) {
            $want = $saved."${p}Enabled"
            if ($want -and [string](Get-NetFirewallProfile -Name $p).Enabled -ne $want) {
                Set-NetFirewallProfile -Name $p -Enabled $want
                $Ansible.Changed = $true
            }
        }
    }
    if (Test-Path $StateKey) {
        # The flag first: it is what marks the state as saved
        Remove-ItemProperty -Path $StateKey -Name Saved -ErrorAction SilentlyContinue
        Remove-Item -Path $StateKey -Recurse
        $Ansible.Changed = $true
    }
    $Ansible.Result = Get-State
    return
}

# --- on ----------------------------------------------------------------------------

$allowed = [System.Collections.Generic.List[hashtable]]::new()

# Loopback, link-local, multicast and broadcast: the host's own traffic and the
# local segment's discovery protocols; none of them reaches past the router.
foreach ($a in '127.0.0.0/8', '169.254.0.0/16', '224.0.0.0/4', '255.255.255.255',
               '::1', 'fe80::/10', 'ff00::/8') {
    $allowed.Add((ConvertTo-Range $a))
}

# The network of the address Ansible reaches the host at: the lab. Its prefix, not
# LocalSubnet: the keyword would cover a phone tethered over USB or a Wi-Fi stick too.
$local = $null
$controller = $null
$sshPort = '22'
if ($env:SSH_CONNECTION) {
    $parts = $env:SSH_CONNECTION -split ' '
    $controller = $parts[0]   # reported only: it is not allowed out, it need not be
    $local = $parts[2]
    $sshPort = $parts[3]
} else {
    # Over WinRM there is no SSH_CONNECTION: the port to keep open is Ansible's own,
    # or the lock would cut the connection that has to lift it.
    if ($ManagementPort) { $sshPort = $ManagementPort }
}
if (-not $local -and $HostAddress) {
    $ip = $null
    if ([System.Net.IPAddress]::TryParse($HostAddress, [ref]$ip)) { $local = $HostAddress }
}
$subnet = $null
if ($AutoSubnet) {
    $addr = if ($local) { Get-NetIPAddress -IPAddress $local -ErrorAction SilentlyContinue | Select-Object -First 1 }
    if (-not $addr) {
        throw ("Cannot tell the lab network: no SSH_CONNECTION and ansible_host '$HostAddress' " +
               'is not an address of this host. Set win_workman_web_lock_allow and ' +
               'win_workman_web_lock_auto_subnet false.')
    }
    $subnet = '{0}/{1}' -f $addr.IPAddress, $addr.PrefixLength
    $allowed.Add((ConvertTo-Range $subnet))
}
$ifIndex = if ($local) {
    (Get-NetIPAddress -IPAddress $local -ErrorAction SilentlyContinue | Select-Object -First 1).InterfaceIndex
}
foreach ($a in $Allow) { $allowed.Add((ConvertTo-Range $a)) }
if (-not $AutoSubnet -and $Allow.Count -eq 0) {
    throw 'Nothing allowed: set win_workman_web_lock_allow or leave win_workman_web_lock_auto_subnet on.'
}

# Blocked = the complement of allowed, plus what is denied anyway (a proxy inside
# the lab network would be a way out: Tor can go through an HTTP proxy).
$denied = @($Deny | ForEach-Object { ConvertTo-Range $_ })
$blocked = [System.Collections.Generic.List[string]]::new()
foreach ($f in 4, 6) {
    $max = [System.Numerics.BigInteger]::Pow(2, $(if ($f -eq 4) { 32 } else { 128 })) - [System.Numerics.BigInteger]::One
    $joined = @(Join-Range @($allowed | Where-Object { $_.Family -eq $f }))
    $ranges = @(Get-Complement $joined $max $f) + @($denied | Where-Object { $_.Family -eq $f })
    foreach ($r in @(Join-Range $ranges)) { $blocked.Add((Format-Range $r)) }
}

# Name resolution goes to the DNS servers of the lab interface: warn if they are cut off
$blockedRanges = @($blocked | ForEach-Object { ConvertTo-Range $_ })
$dnsCut = @()
if ($ifIndex) {
    $dns = @((Get-DnsClientServerAddress -InterfaceIndex $ifIndex).ServerAddresses)
    $dnsCut = @($dns | Where-Object { Test-InRanges $_ $blockedRanges })
}

# Pin the Wi-Fi network before anything else changes, so that a failure here leaves
# the host as it was. Allow first: denyall alone would drop the network the host is on.
#
# The SSID comes from the last 'connected' event (8001) of the interface in the
# WLAN-AutoConfig log, whose fields are named. netsh wlan show interfaces and the
# WLAN API do not give it on Windows 11 with location services off, even to an
# administrator; the network profile's name is usually the SSID but not always
# ("Network 2"), and a wrong one followed by denyall would cut the host off.
$wifiSsid = $null
$adapter = if ($ifIndex) { Get-NetAdapter -InterfaceIndex $ifIndex -ErrorAction SilentlyContinue }
if ($PinWifi -and $adapter -and $adapter.NdisPhysicalMedium -eq 9) {   # Native 802.11
    $guid = ([string]$adapter.InterfaceGuid).Trim('{}').ToLower()
    $events = Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-WLAN-AutoConfig/Operational'; Id = 8001 } `
        -MaxEvents 200 -ErrorAction SilentlyContinue
    foreach ($e in $events) {   # newest first
        $data = @{}
        foreach ($d in ([xml]$e.ToXml()).Event.EventData.Data) { $data[$d.Name] = [string]$d.'#text' }
        if (([string]$data.InterfaceGuid).Trim('{}').ToLower() -eq $guid) { $wifiSsid = $data.SSID; break }
    }
    if (-not $wifiSsid) {
        throw ("Cannot tell the Wi-Fi network of $($adapter.Name): no 'connected' event (8001) for it " +
               'in the WLAN-AutoConfig log. Nothing changed. Reconnect it to the lab network, or set ' +
               'win_workman_web_lock_wifi_pin false (and remove the other known networks by hand).')
    }
    $saved = Get-ItemProperty -Path $StateKey -ErrorAction SilentlyContinue
    if ($saved.WifiSsid -and [string]$saved.WifiSsid -ne $wifiSsid) { Remove-WifiPin $saved }
    if (-not (Get-ItemProperty -Path $StateKey -ErrorAction SilentlyContinue).WifiSsid) {
        $newKey = -not (Test-Path $StateKey)
        if ($newKey) { New-Item -Path $StateKey -Force | Out-Null }
        Set-ItemProperty -Path $StateKey -Name WifiSsid -Value $wifiSsid
        $Ansible.Changed = $true
        try {
            $q = $wifiSsid -replace '"', '\"'
            Invoke-Netsh "wlan add filter permission=allow ssid=`"$q`" networktype=infrastructure" | Out-Null
            Invoke-Netsh 'wlan add filter permission=denyall networktype=infrastructure' | Out-Null
            # A wrong SSID drops the network at once. The SSH session outlives that by
            # far, so there is time to take the filters back.
            $deadline = (Get-Date).AddSeconds(15)
            do {
                Start-Sleep -Seconds 1
                $up = (Get-NetAdapter -InterfaceIndex $ifIndex).Status -eq 'Up' -and
                      [bool](Get-NetIPAddress -IPAddress $local -ErrorAction SilentlyContinue)
                if (-not $up) { throw "the interface lost the network after the filters for '$wifiSsid'" }
            } while ((Get-Date) -lt $deadline)
        } catch {
            Remove-WifiPin (Get-ItemProperty -Path $StateKey -ErrorAction SilentlyContinue)
            if ($newKey) { Remove-Item -Path $StateKey -Recurse -ErrorAction SilentlyContinue }
            throw ("Cannot pin the Wi-Fi network, filters taken back, nothing locked: $($_.Exception.Message). " +
                   'Set win_workman_web_lock_wifi_pin false (and remove the other known networks by hand).')
        }
    }
} elseif (-not $PinWifi) {
    Remove-WifiPin (Get-ItemProperty -Path $StateKey -ErrorAction SilentlyContinue)
}

# Save the profiles' local setting once: a second 'on' keeps what the host had first
$saved = Get-ItemProperty -Path $StateKey -ErrorAction SilentlyContinue
if (-not ($saved -and $saved.Saved -eq 1)) {
    if (-not (Test-Path $StateKey)) { New-Item -Path $StateKey -Force | Out-Null }
    foreach ($p in $profiles) {
        Set-ItemProperty -Path $StateKey -Name "${p}Enabled" -Value ([string](Get-NetFirewallProfile -Name $p).Enabled)
    }
    New-ItemProperty -Path $StateKey -Name Saved -Value 1 -PropertyType DWord -Force | Out-Null
    $Ansible.Changed = $true
}

# Inbound first, before any profile is turned on. SSH from anywhere, the others from
# what their 'from' says: 'lab' is the lab network and the allowed addresses.
$lab = @(@($subnet) + @($Allow) | Where-Object { $_ } |
         ForEach-Object { Format-Range (ConvertTo-Range $_) } | Sort-Object -Unique)
$wanted = @('win_workman-web_lock-in-ssh')
Set-Rule -Name 'win_workman-web_lock-in-ssh' -Display 'Web lock: ssh in (win_workman)' `
    -Direction Inbound -RuleAction Allow -Remote @('Any') -Port $sshPort
foreach ($i in $Inbound) {
    $from = if ($null -eq $i.from) { @('lab') } else { @($i.from | ForEach-Object { [string]$_ }) }
    $protocol = if ($i.protocol) { ([string]$i.protocol).ToUpper() } else { 'TCP' }
    $remote = if ($from -contains 'any') { @('Any') }
              elseif ($from -contains 'lab') { $lab }
              else { @($from | ForEach-Object { Format-Range (ConvertTo-Range $_) } | Sort-Object -Unique) }
    $name = "win_workman-web_lock-in-$($i.name)"
    $wanted += $name
    Set-Rule -Name $name -Display "Web lock: $($i.name) in (win_workman)" -Direction Inbound `
        -RuleAction Allow -Remote $remote -Port ([string]$i.port) -Protocol $protocol
}
# An entry taken out of the list takes its rule with it
$stale = @(Get-NetFirewallRule -Group $RuleGroup -Direction Inbound -ErrorAction SilentlyContinue |
           Where-Object { $wanted -notcontains $_.Name })
if ($stale) { $stale | Remove-NetFirewallRule; $Ansible.Changed = $true }

foreach ($p in $profiles) {
    if ([string](Get-NetFirewallProfile -Name $p).Enabled -ne 'True') {
        Set-NetFirewallProfile -Name $p -Enabled True
        $Ansible.Changed = $true
    }
}

Set-Rule -Name $RuleName -Display 'Web lock (win_workman)' -Direction Outbound `
    -RuleAction Block -Remote @($blocked)

# What the host enforces, after group policy: a GPO can turn a profile off or keep
# local rules from applying, and then the lock would only be on paper.
$state = Get-State
$off = @($state.profiles | Where-Object { $_.enabled -ne 'True' } | ForEach-Object { $_.name })
if (-not $state.active -or $off) {
    throw ("The lock is not in force (group policy?): rule active=$($state.active), " +
           "profiles off: $($off -join ', '). Run web_lock-off to remove it.")
}

$state.subnet = $subnet
$state.controller = $controller
$state.ssh_port = $sshPort
$state.dns_blocked = $dnsCut
$state.interface = if ($adapter) { '{0} ({1})' -f $adapter.Name, $adapter.InterfaceDescription } else { $null }
$Ansible.Result = $state
