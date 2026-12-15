# vcredist14 — Visual C++ Redistributable 2015-2022 (x64)

Microsoft Visual C++ v14 Redistributable, x64 only (`registry` provider,
`/quiet /norestart`). Installed by the `on` of `goldendict`, `mysql_server`,
`mysql_workbench`, `ntop`, `seb` and `sketchup2026`.

## Notes

- Pinned to a versioned download instead of the evergreen
  `aka.ms/vc14/vc_redist.x64.exe`: unversioned, the install ran at every play, once
  more for every dependent role. To bump, follow the aka.ms redirect and read
  `ProductVersion` from the installer (also the `DisplayVersion` of the entry); the
  permalink path carries the file's sha256.
- `searchName` is `Microsoft Visual C++*Redistributable (x64)*`: a looser pattern
  matched the x86 redistributable, which, picked when its version was higher, hid a
  missing or older x64 one. It also matches the 2012 and 2013 x64 redistributables:
  on a host with one of those and no v14, `off` removes it.
