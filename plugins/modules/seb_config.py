#!/usr/bin/python
# -*- coding: utf-8 -*-

from __future__ import annotations

DOCUMENTATION = r'''
---
module: seb_config
short_description: Generate or remove a Safe Exam Browser .seb settings file
version_added: "0.1.0"
description:
  - Generates an unencrypted Safe Exam Browser client settings file (.seb) from a settings dictionary.
  - Can also remove a generated file.
options:
  dest:
    description:
      - Destination path of the .seb file on the managed node.
    type: path
    required: true
  settings:
    description:
      - Safe Exam Browser settings dictionary to serialize as XML plist.
      - Required when C(state=present).
    type: dict
    required: false
    default: {}
  state:
    description:
      - Whether the settings file should exist.
    type: str
    choices: [present, absent]
    default: present
author:
  - lineadicomando
'''

EXAMPLES = r'''
- name: Generate SebClientSettings.seb
  lineadicomando.win_workman.seb_config:
    dest: 'C:\\ProgramData\\SafeExamBrowser\\SebClientSettings.seb'
    state: present
    settings:
      startURL: 'https://moodle.example.test'
      allowQuit: false

- name: Remove SebClientSettings.seb
  lineadicomando.win_workman.seb_config:
    dest: 'C:\\ProgramData\\SafeExamBrowser\\SebClientSettings.seb'
    state: absent
'''

RETURN = r'''
dest:
  description: Destination file path.
  returned: always
  type: str
changed:
  description: Whether any change was made.
  returned: always
  type: bool
size:
  description: Generated file size in bytes when state=present.
  returned: when state=present
  type: int
state:
  description: Final state.
  returned: always
  type: str
config_key:
  description: >
    SEB Config Key of the settings, as SEB and Moodle derive it: SHA-256 (hex)
    of the SEB-JSON of the settings without originatorVersion (dictionaries
    sorted by key case-insensitively, empty dictionaries dropped, no
    whitespace, slashes and backslashes not escaped). See
    https://safeexambrowser.org/developer/seb-config-key.html
  returned: when state=present
  type: str
'''

import base64
import datetime
import gzip
import hashlib
import json
import os
import plistlib

from ansible.module_utils.basic import AnsibleModule


def _ensure_parent(path: str) -> None:
    parent = os.path.dirname(path)
    if parent and not os.path.exists(parent):
        os.makedirs(parent, exist_ok=True)


def _build_payload(settings: dict) -> bytes:
    try:
        return plistlib.dumps(settings, fmt=plistlib.FMT_XML, sort_keys=True)
    except Exception as exc:  # pragma: no cover - defensive
        raise ValueError("Unable to serialize settings as plist XML: {0}".format(exc))


def _seb_json_value(value):
    """One value of the SEB-JSON, the input of the Config Key."""
    if isinstance(value, dict):
        items = []
        for key, item in value.items():
            item = _seb_json_value(item)
            if isinstance(item, dict) and not item:
                continue  # empty dictionaries are dropped
            items.append((key, item))
        # Case-insensitive order, lower case first when two keys differ only in
        # case (allowWlan before allowWLAN), as SEB and Moodle (ICU root) sort.
        items.sort(key=lambda kv: (kv[0].casefold(), kv[0].swapcase()))
        return dict(items)
    if isinstance(value, list):
        items = [_seb_json_value(item) for item in value]
        return [item for item in items if not (isinstance(item, dict) and not item)]
    if isinstance(value, bytes):
        return base64.b64encode(value).decode('ascii')
    if isinstance(value, datetime.datetime):
        if value.tzinfo is None:
            value = value.replace(tzinfo=datetime.timezone.utc)
        return value.astimezone(datetime.timezone.utc).isoformat(timespec='seconds')
    return value


def seb_config_key(settings: dict) -> str:
    """SEB Config Key: SHA-256 of the SEB-JSON of the settings."""
    root = _seb_json_value({k: v for k, v in settings.items() if k != 'originatorVersion'})
    text = json.dumps(root if root else [], ensure_ascii=False, separators=(',', ':'))
    # SEB-JSON escapes no backslash (URL filter rules carry regex ones).
    text = text.replace('\\\\', '\\')
    return hashlib.sha256(text.encode('utf-8')).hexdigest()


def _build_seb_file(settings: dict) -> bytes:
    # mtime=0 ensures deterministic output for idempotency
    xml_gz = gzip.compress(_build_payload(settings), mtime=0)
    return gzip.compress(b'plnd' + xml_gz, mtime=0)


def run_module() -> None:
    module_args = dict(
        dest=dict(type='path', required=True),
        settings=dict(type='dict', required=False, default={}),
        state=dict(type='str', required=False, default='present', choices=['present', 'absent']),
    )

    module = AnsibleModule(argument_spec=module_args, supports_check_mode=True)

    dest = module.params['dest']
    settings = module.params['settings']
    state = module.params['state']

    result = {
        'changed': False,
        'dest': dest,
        'state': state,
    }

    if state == 'absent':
        exists = os.path.exists(dest)
        if exists:
            if module.check_mode:
                result['changed'] = True
                module.exit_json(**result)
            try:
                os.remove(dest)
            except OSError as exc:
                module.fail_json(msg="Failed to remove file '{0}': {1}".format(dest, exc), **result)
            result['changed'] = True
        module.exit_json(**result)

    if not isinstance(settings, dict):
        module.fail_json(msg="'settings' must be a dictionary when state=present", **result)

    try:
        payload = _build_seb_file(settings)
    except ValueError as exc:
        module.fail_json(msg=str(exc), **result)

    current = None
    if os.path.exists(dest):
        try:
            with open(dest, 'rb') as existing_file:
                current = existing_file.read()
        except OSError as exc:
            module.fail_json(msg="Failed to read existing file '{0}': {1}".format(dest, exc), **result)

    if current != payload:
        result['changed'] = True
        if not module.check_mode:
            try:
                _ensure_parent(dest)
                with open(dest, 'wb') as out:
                    out.write(payload)
            except OSError as exc:
                module.fail_json(msg="Failed to write file '{0}': {1}".format(dest, exc), **result)

    result['size'] = len(payload)
    result['config_key'] = seb_config_key(settings)
    module.exit_json(**result)


def main() -> None:
    run_module()


if __name__ == '__main__':
    main()
