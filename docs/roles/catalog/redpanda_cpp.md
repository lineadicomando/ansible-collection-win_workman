# redpanda_cpp — Red Panda C++

Red Panda C++, a maintained Dev-C++ successor: 64-bit build with the bundled MinGW64
GCC, for all users under `%ProgramFiles%\RedPanda-Cpp`, `registry` provider. No
variables. Upstream's 32-bit, portable and `NoCompiler` variants are not covered.

## Notes

- The replacement for `orwell_devcpp` (unmaintained) and `embarcadero_devcpp`: same
  workflow, project format and `.dev`/`.c`/`.cpp`/header associations. Install them
  side by side only to compare: whichever is installed last owns the associations.
- NSIS with the MultiUser extension: `/AllUsers` makes install, shortcuts and file
  associations machine-wide. The installer creates the all-users desktop and Start
  Menu shortcuts and its uninstaller removes them, so the schema declares none.
- `DisplayName` is `<app name> (<arch>)`, hence `searchName: "Red Panda C++*"`.
- The upstream uninstaller removes the `DevCpp.*` ProgID keys but leaves the eight
  extension keys under `HKLM:\Software\Classes` pointing at them. `off` runs an
  `after_uninstall_ps_script` that drops only the extensions whose ProgID is gone, so
  an `orwell_devcpp` or `embarcadero_devcpp` still installed keeps its associations.
