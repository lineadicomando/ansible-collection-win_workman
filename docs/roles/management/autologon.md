# autologon — Windows automatic logon

Enables or removes automatic logon with `ansible.windows.win_auto_logon`, or logs an
account on at the console now, without a restart.

## Actions

| Action | Does |
|---|---|
| `on` (default) | Enable autologon for `win_workman_autologon_user`; fails if the user is empty, or an administrator of the host (local Administrators, nested domain groups included) unless `win_workman_autologon_allow_admin` |
| `off` | Disable autologon and remove the stored credentials |
| `logon` | Log `win_workman_autologon_user` on at the console now, without a restart, then leave autologon as it was; same account checks as `on` |

## Variables

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_autologon_user` | `""` | Account to log on (`user`, `DOMAIN\user`); required |
| `win_workman_autologon_password` | `""` | Its password (vault it); empty for an account without a password |
| `win_workman_autologon_allow_admin` | `false` | Allow an account that administers the host |
| `win_workman_autologon_restart` | `false` | Restart (`pkg_utils` `restart`) after `on`/`off`, only when something changed |
| `win_workman_autologon_logon_timeout` | `300` | Seconds `logon` waits for the account's desktop after the logoff |
| `win_workman_autologon_replace_session` | `false` | Let `logon` log off a user found at the console (unsaved work is lost) |

## logon

Winlogon starts an autologon at boot, and after a logoff only when `ForceAutoLogon` is
`1`: with `AutoAdminLogon` alone a logoff leaves the logon screen, also when the console
session logged off is the logon screen itself. `logon`:

1. reads the console session (`WTSGetActiveConsoleSessionId`) and its user;
2. does nothing when the account's desktop (its `explorer.exe`) is already there; fails
   when another user is at the console, unless `win_workman_autologon_replace_session`,
   and when autologon is enabled for another account (its stored password would be
   lost);
3. enables autologon for the account, sets `ForceAutoLogon` to `1`, logs off the console
   session and waits for the account's `explorer.exe` in the new one;
4. always, success or not: removes autologon and its password, unless `on` had enabled
   it for the same account, and gives `ForceAutoLogon` back its previous value.

The wait ends when `explorer.exe` starts: at a first logon Windows still shows its
animation for up to a minute. It fails after `win_workman_autologon_logon_timeout` on a
wrong password, on a legal notice (`LegalNoticeCaption`/`LegalNoticeText`: it holds
autologon until someone confirms it), and when a domain account's domain controller is
out of reach. The password is not checked when the account is already at the console.
An account without a password needs no `win_workman_autologon_password` (Windows allows
a blank password at the console, `LimitBlankPasswordUse` only stops it over the network).
Test: `tests/autologon_logon.yaml` of win_edulab.

## Notes

- The password is kept as the LSA secret `DefaultPassword`: encrypted, but any
  administrator of the host can decrypt it. Use a dedicated low-privilege account. With
  `logon` it is there only for the seconds of the logon.
- Until v0.23.x the account defaulted to the connection account (`ansible_user`,
  `ansible_password`): a bare `autologon-on` gave the administrator's desktop to whoever
  sat at the PC. Since v0.24.0 there is no default.
