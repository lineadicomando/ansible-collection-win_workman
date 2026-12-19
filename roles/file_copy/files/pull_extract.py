#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Extract a zip fetched by file_copy pull into the pull folder of its host.

    pull_extract.py <zip> <parent> <name>

The zip was built on the host, which is trusted less than the controller: every
entry must sit below <name>/, with '/' separators, no '..', no absolute path and
no symbolic link, or nothing is extracted. The files land in <parent>/<name>/,
as the one-by-one fetch would put them. A file whose size and CRC already match
is not written again; files present only on the controller stay, as with fetch.
Output: {"files": <entries>, "written": <files written>}.
"""
import json
import os
import shutil
import stat
import sys
import zipfile
import zlib


def crc32(path):
    crc = 0
    with open(path, 'rb') as handle:
        for block in iter(lambda: handle.read(1 << 20), b''):
            crc = zlib.crc32(block, crc)
    return crc


def check(entries, name):
    bad = []
    for info in entries:
        parts = info.filename.rstrip('/').split('/')
        mode = info.external_attr >> 16
        if (parts[0] != name or '..' in parts or '' in parts[1:]
                or '\\' in info.filename or ':' in info.filename
                or stat.S_ISLNK(mode)):
            bad.append(info.filename)
    return bad


def unsafe_link(path, root):
    """A symbolic link anywhere from root down to path (root itself excluded)."""
    rel = os.path.relpath(path, root)
    current = root
    for part in rel.split(os.sep):
        current = os.path.join(current, part)
        if os.path.islink(current):
            return True
    return False


def main(zip_path, parent, name):
    parent = os.path.abspath(parent)
    with zipfile.ZipFile(zip_path) as archive:
        entries = archive.infolist()
        bad = check(entries, name)
        if bad:
            raise SystemExit('unsafe names in the zip: ' + ', '.join(bad[:20]))
        written = 0
        files = 0
        for info in entries:
            target = os.path.join(parent, *info.filename.rstrip('/').split('/'))
            if unsafe_link(target, parent):
                raise SystemExit('a symbolic link on the controller is on the path of ' + info.filename)
            if info.is_dir():
                os.makedirs(target, exist_ok=True)
                continue
            files += 1
            os.makedirs(os.path.dirname(target), exist_ok=True)
            if (os.path.isfile(target) and os.path.getsize(target) == info.file_size
                    and crc32(target) == info.CRC):
                continue
            with archive.open(info) as source, open(target, 'wb') as dest:
                shutil.copyfileobj(source, dest)
            written += 1
    print(json.dumps({'files': files, 'written': written}))


if __name__ == '__main__':
    if len(sys.argv) != 4:
        raise SystemExit(__doc__)
    main(*sys.argv[1:])
