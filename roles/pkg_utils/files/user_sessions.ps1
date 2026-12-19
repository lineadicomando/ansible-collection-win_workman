# Get-WinWorkmanUserSessions: the user sessions open on the host, as ordered hashtables
# (SessionId, UserName, State). Read by tasks/user_sessions.yaml and by the scheduled
# script of autoshutdown nouser, so both judge a session the same way: every state with
# a user counts (a locked workstation is Active, a user switched away from or dropped
# from RDP is Disconnected); session 0 and the NT AUTHORITY / NT SERVICE accounts are
# left out. Throws when the listing fails: an empty list must mean no session.
function Get-WinWorkmanUserSessions {
    if (-not ('WinMgmtWtsSessions' -as [type])) {
      Add-Type -ErrorAction Stop -TypeDefinition (@(
        'using System;',
        'using System.Runtime.InteropServices;',
        '[StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]',
        'public struct WinMgmtWtsSessionEntry {',
        '  public int SessionId;',
        '  [MarshalAs(UnmanagedType.LPTStr)] public string WinStationName;',
        '  public int State;',
        '}',
        'public static class WinMgmtWtsSessions {',
        '  [DllImport("wtsapi32.dll", SetLastError=true)]',
        '  public static extern bool WTSEnumerateSessions(IntPtr hServer, int reserved, int version, out IntPtr ppSessionInfo, out int count);',
        '  [DllImport("wtsapi32.dll")]',
        '  public static extern void WTSFreeMemory(IntPtr pMemory);',
        '  [DllImport("wtsapi32.dll", SetLastError=true, CharSet=CharSet.Unicode)]',
        '  public static extern bool WTSQuerySessionInformation(IntPtr hServer, int sessionId, int infoClass, out IntPtr ppBuffer, out int bytesReturned);',
        '}'
      ) -join [Environment]::NewLine)
    }

    # WTS_CONNECTSTATE_CLASS and WTS_INFO_CLASS values
    $stateNames = 'Active', 'Connected', 'ConnectQuery', 'Shadow', 'Disconnected', 'Idle', 'Listen', 'Reset', 'Down', 'Init'
    $WTSUserName = 5
    $WTSDomainName = 7

    function Get-WtsText([int]$SessionId, [int]$InfoClass) {
      $buffer = [IntPtr]::Zero
      $bytes = 0
      try {
        if (-not [WinMgmtWtsSessions]::WTSQuerySessionInformation([IntPtr]::Zero, $SessionId, $InfoClass, [ref]$buffer, [ref]$bytes) -or $bytes -le 2) {
          return ''
        }
        return [Runtime.InteropServices.Marshal]::PtrToStringUni($buffer)
      }
      finally {
        if ($buffer -ne [IntPtr]::Zero) { [WinMgmtWtsSessions]::WTSFreeMemory($buffer) }
      }
    }

    $list = [IntPtr]::Zero
    $count = 0
    if (-not [WinMgmtWtsSessions]::WTSEnumerateSessions([IntPtr]::Zero, 0, 1, [ref]$list, [ref]$count)) {
      throw "WTSEnumerateSessions failed with Win32Error=$([Runtime.InteropServices.Marshal]::GetLastWin32Error())"
    }
    $sessions = @()
    try {
      $size = [Runtime.InteropServices.Marshal]::SizeOf([type]'WinMgmtWtsSessionEntry')
      for ($i = 0; $i -lt $count; $i++) {
        $entry = [Runtime.InteropServices.Marshal]::PtrToStructure([IntPtr]($list.ToInt64() + $i * $size), [type]'WinMgmtWtsSessionEntry')
        if ($entry.SessionId -le 0) { continue }
        $user = Get-WtsText $entry.SessionId $WTSUserName
        if (-not $user) { continue }
        $domain = Get-WtsText $entry.SessionId $WTSDomainName
        $full = if ($domain) { "$domain\$user" } else { $user }
        if ($full -match '^NT (AUTHORITY|SERVICE)\\') { continue }
        $sessions += [ordered]@{ SessionId = $entry.SessionId; UserName = $full; State = $stateNames[$entry.State] }
      }
    }
    finally {
      [WinMgmtWtsSessions]::WTSFreeMemory($list)
    }
    $sessions
}
