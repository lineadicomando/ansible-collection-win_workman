# patchcleaner — PatchCleaner

Installs PatchCleaner, which finds orphaned `.msi`/`.msp` files in
`C:\Windows\Installer`; the role cleans nothing. The vendor ships an `.exe` wrapper:
`on` extracts the MSI from it with 7-Zip and installs that (`msi` provider,
`/qn /norestart`).
