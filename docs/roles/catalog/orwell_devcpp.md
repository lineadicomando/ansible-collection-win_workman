# orwell_devcpp — Orwell Dev-C++

Orwell Dev-C++ with its bundled TDM-GCC, from the NSIS installer on SourceForge,
`registry` provider. No variables. Unmaintained (last release 2015); maintained
alternative: [redpanda_cpp](redpanda_cpp.md).

## Notes

- Detected as `Dev-C++`; `off` runs the NSIS uninstaller (`uninstall_via_helper`).
- Shares the `DevCpp.*` file associations with `embarcadero_devcpp` and
  `redpanda_cpp`: whichever is installed last owns them.
