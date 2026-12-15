# vscode — Visual Studio Code

Visual Studio Code, machine-wide from the system installer (Inno Setup), `registry`
provider.

## Variables

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_vscode_shortcuts` | `false` | Manage `%Public%\Desktop\Visual Studio Code.lnk` through the schema's `shortcuts`; `off` removes it whatever the value |

## Notes

- Installed with `/TASKS=desktopicon,addtopath /MERGETASKS=!runcode`: the installer
  makes its own desktop icon, puts `code` on the system PATH and does not launch the
  editor at the end of a silent install. Its icon has the same name as the schema's,
  so `false` does not mean "no desktop icon".
