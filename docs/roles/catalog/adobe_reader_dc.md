# adobe_reader_dc — Adobe Acrobat Reader DC

Installs the 64-bit MUI Acrobat Reader (continuous track) from Adobe's bootstrapper
EXE, which wraps an MSI (`/sAll /rs /msi EULA_ACCEPT=YES`: no prompts, no reboot).
Detected as `Adobe Acrobat (64-bit)`.

## Notes

- The download directory is not listable (403): the URL is built from the version;
  how to find a new one is at the top of `vars/main.yaml`.
- Adobe publishes no digest: the checksum was computed on the downloaded installer
  (size checked against the server's content-length).
- Full cycle tested 2026-11-25 on a Windows test VM; `off` also removes the ARM
  (update) service and the shortcuts.
