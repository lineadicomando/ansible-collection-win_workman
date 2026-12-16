# p7zip — 7-Zip

7-Zip, official MSI (`msi` provider), 64-bit by default.

## Actions

| Action | Does |
|---|---|
| `<action>-32bit` | any standard action on the x86 MSI, under `%ProgramFiles(x86)%`: `p7zip-on-32bit` |

## Notes

- `off` also deletes the install directory of the selected architecture.
- Each architecture has its own entry and both can be installed side by side:
  `searchName` is `7-Zip * (x64*)` for 64-bit (MSI `(x64 edition)`, EXE `(x64)`) and
  `7-Zip [0-9]*.[0-9][0-9]` for 32-bit, so `info`, `on` and `off` see only the
  selected one. `on` does not remove the other architecture: an older x86 7-Zip stays
  beside a new x64 until `p7zip-off-32bit`. Tested 2026-12-16 on a Windows test VM.
