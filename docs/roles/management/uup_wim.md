# uup_wim — Windows image for DISM repairs, from UUP dump

Builds, on a Windows host, an `install.wim` of the very build a PC runs, updates
integrated, for [`wim-repair`](system-tools.md#wim). For when Windows Update cannot
repair the component store and the Microsoft ISO, of an older build, lacks what later
cumulatives installed. UUP dump is a community site, not Microsoft's (see Notes).

## Actions

| Action | Does |
|---|---|
| `build` *(default)* | download the UUP set, make `install.wim`, check that it is the build and language asked, bring it to the controller |
| `search` | list the builds at UUP dump that start with `win_workman_uup_wim_build` (`26200` or `26200.10075`), and the host's; changes nothing |
| `clean` | stop a running build, discard what it mounted, remove the working folder |
| `on` / `off` | aliases of `build` / `clean` |

## How it runs

A run targets **exactly one host** (checked), Windows 10 or 11, set apart for this: not a
PC in use, never the controller. `search` and the downloads need the Internet there.

```bash
ansible-playbook lineadicomando.win_workman.win_workman -l PC01 \
  -e '{"todo": "uup_wim-build", "win_workman_uup_wim_build": "26200.10075"}'
```

1. wait until the host has been up 5 minutes; fail on a pending restart;
2. make the working folder (SYSTEM and Administrators only; a folder the role did not
   make is refused), check the free space;
3. in a SYSTEM scheduled task: the list from UUP dump, the files from Microsoft, each
   checked against the sha256 of the list, then UUP dump's converter (pinned by digest);
4. read the image: one edition, version `10.0.<build>`, the language asked;
5. fetch it as `install-<build>-<lang>-<edition>.wim`, compare the sha256, remove the
   working folder.

A run that loses the connection does not stop the build: run the same again and it
follows the one under way, or brings away the image already made. After a failure the downloads stay, and the next build goes
on from them.

## Variables

| Variable | Default | Meaning |
|---|---|---|
| `win_workman_uup_wim_build` | `""` | build, like `26200.10075`; required |
| `win_workman_uup_wim_lang` | `it-it` | language |
| `win_workman_uup_wim_edition` | `professional` | edition, as UUP dump names it |
| `win_workman_uup_wim_uuid` | `""` | the update, when several have the build |
| `win_workman_uup_wim_root` | `{{ win_workman_storage_path }}/uup_wim` | controller folder of the images |
| `win_workman_uup_wim_fetch` | `true` | `false` leaves the image on the host alone |
| `win_workman_uup_wim_dir` | `C:\uup_wim` | working folder on the host, no spaces, not the root of a drive |
| `win_workman_uup_wim_min_free_gib` | `60` | free space needed on its drive |
| `win_workman_uup_wim_keep` | `false` | keep downloads and image on the host |
| `win_workman_uup_wim_timeout` | `21600` | seconds the run waits for the whole build; past it the run fails, the build goes on and a new run follows it |

## Notes

- **Trust.** Files come from `*.dl.delivery.mp.microsoft.com` over plain HTTP; what they
  are checked against is the list of UUP dump, over HTTPS. The converter is UUP dump's
  too, and runs as SYSTEM. Hence the host set apart.
- The converter mounts and expands in `MountUUP` and `W10UIuup` at the root of the drive,
  with that root's rights: no other users on the host during a build.
- Measured on a VM (2 vCPU, 4 GB): 8.2 GB downloaded, 1 h 34 to 2 h 11 to convert, about 40 GB
  of disk, an image of 7.2 GB.
- Signed addresses expire about 12 minutes after the list: the script lists again and
  resumes; a digest that changes between two lists stops it.
- The converter's exit code is no verdict, so the image is read. A cumulative update
  restarts Windows twice and shows its build before the second, hence the 5 minutes.
- Source for `wim-repair`: a path local to the PC, `wim:C:\...\install-….wim:1`.
- `win_workman_uup_wim_root` must be on a disk: a `/tmp` in memory does not hold 7 GB.
