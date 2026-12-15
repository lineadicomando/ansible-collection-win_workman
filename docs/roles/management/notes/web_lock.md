# web_lock — field notes

Tried on a lab of Windows 11 26H2 notebooks on Wi-Fi (Italian, location services off, a
second known network in range), 2026-12-04: with the Wi-Fi pin the host stayed on the
lab network, showed no other network and kept Veyon; `off` removed rules and filters and
the other networks came back. `off` also clears a lock made before the pin existed.
Event 8001's field names are not localised, and `netsh wlan add filter` works without
location services.
