# autologon — Windows automatic logon

Enables or removes automatic logon with `ansible.windows.win_auto_logon`.

## Actions

| Action | Does |
|---|---|
| `on` (default) | Enable autologon for `win_workman_autologon_user`; fails if the user is empty, or an administrator of the host (local Administrators, nested domain groups included) unless `win_workman_autologon_allow_admin` |
| `off` | Disable autologon and remove the stored credentials |

## Variables

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_autologon_user` | `""` | Account to log on (`user`, `DOMAIN\user`); required |
| `win_workman_autologon_password` | `""` | Its password (vault it) |
| `win_workman_autologon_allow_admin` | `false` | Allow an account that administers the host |
| `win_workman_autologon_restart` | `false` | Restart (`pkg_utils` `restart`) after `on`/`off`, only when something changed |

## Notes

- The password is kept as the LSA secret `DefaultPassword`: encrypted, but any
  administrator of the host can decrypt it. Use a dedicated low-privilege account.
- Until v0.23.x the account defaulted to the connection account (`ansible_user`,
  `ansible_password`): a bare `autologon-on` gave the administrator's desktop to whoever
  sat at the PC. Since v0.24.0 there is no default.
