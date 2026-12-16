# AutoCAD roles

Backlog entries of the collection, indexed in [`TODO.md`](../../TODO.md).

## End-to-end validation on a real host

**Priority:** on hold — back to P1 if AutoCAD LT is to be rolled out to a lab again  
**Status:** suspended (2026-12-15): no host with AutoCAD is left to validate on

- `autocadlt2026-on` has never run end to end since `9304d43` rewrote its presence
  detection: the 2.7 GB install, the `db-bootstrap` polling and the licence
  registration through `AdskLicensingInstHelper` are unverified.
- `autocadlt2023-off` was validated on one production host (2026-09-11); `off-full`
  was not (that host still had exactly the leftovers it targets).
- `autocadlt2026-off-full` has never run since the GUIDs became runtime-resolved
  (`65baf6b`).
- `autocadlt2026-off` and `autocadlt2023-off` changed statically on 2026-12-16 (review
  2026-12, `f0dfdc0`): ODIS paths quoted in both; in 2026 only, the locale chosen from
  the bundle manifests on disk in a fact of its own (it no longer pins the language for
  a later `autocadlt2026-on-<lang>`), 3010 accepted and a verify step after the
  uninstall, as 2023 already had. `autocadlt2026-on` also lets the inventory language
  win over the detected one (`e41f60d`). Exercise `off` on the first host with AutoCAD
  LT 2026.
- `secure_dir` of `C:\Autodesk` in `autocadlt2026/tasks/act_on.yaml` never ran (the
  role itself is tested, with `win_iso`): check the ACL at the first `on`.

## Promote `odis_uninstall` and `find_products` to `pkg_utils`

**Priority:** on hold — refactoring; waits for the end-to-end validation above  
**Status:** suspended with it (2026-12-15)

`roles/autocadlt2023/tasks/` and `roles/autocadlt2026/tasks/` carry identical copies of
`odis_uninstall.yaml` (ODIS uninstall waiting on the launched process alone) and
`find_products.yaml` (uninstall entries by display-name pattern, since Autodesk
component GUIDs change with every release), duplicated to keep unproven code out of
the shared path. `find_products.yaml` is not Autodesk-specific. Once both have run on
real hosts, move them into `pkg_utils` and include them from there.
