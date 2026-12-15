# p7zip — 7-Zip

7-Zip, official MSI (`msi` provider), 64-bit by default.

## Actions

| Action | Does |
|---|---|
| `<action>-32bit` | any standard action on the x86 MSI, under `%ProgramFiles(x86)%`: `p7zip-on-32bit` |

## Notes

- `off` also deletes the install directory of the selected architecture.
- `searchName` (`7-Zip *`) matches the 64-bit and the 32-bit entries alike: the
  `32bit` token does not change what `info` and `off` find.
