#!/usr/bin/env python3
"""Build the encrypted Instinct Relay memory snapshot.

Reads /downloads/items.json ([{id,s,t}], t <= 300 chars), keeps per-id u
(last-change unix time) in /downloads/.memstate.json, builds
{at, exp=at+7d, items:[{id,s,t,u}]}, encrypts AES-256-GCM with the key from
the file named by MEMSNAP_KEY_FILE, writes /downloads/instinct-relay-memory.json
({"iv": b64, "ct": b64(ciphertext||tag)}) and self-verifies by decrypting.
Privacy: items.json must never contain phone numbers, emails, street
addresses, weight/height/calories, account handles, trusted-people or
third-party info.
"""
import base64
import json
import os
import re
import time

from cryptography.hazmat.primitives.ciphers.aead import AESGCM

DL = os.environ.get('MEMSNAP_DIR', '/downloads')
EXP_DAYS = 7

def load_key():
    """64 hex chars, read from the file named by MEMSNAP_KEY_FILE (a vault write-file path). Never from the repo."""
    p = os.environ.get('MEMSNAP_KEY_FILE', '')
    if not p:
        raise SystemExit('set MEMSNAP_KEY_FILE to the vault file holding the AES key')
    k = open(p).read().strip()
    if not re.fullmatch(r'[0-9a-f]{64}', k):
        raise SystemExit('key file does not hold 64 hex chars')
    return bytes.fromhex(k)

def main():
    items = json.load(open(os.path.join(DL, 'items.json')))
    state_path = os.path.join(DL, '.memstate.json')
    state = {}
    if os.path.exists(state_path):
        state = json.load(open(state_path))
    now = int(time.time())
    out_items = []
    new_state = {}
    for it in items:
        iid, s, t = it['id'], it['s'], it['t']
        if len(t) > 300:
            raise SystemExit(f'item {iid} text over 300 chars')
        prev = state.get(iid)
        u = prev['u'] if prev and prev.get('t') == t else now
        new_state[iid] = {'u': u, 't': t}
        out_items.append({'id': iid, 's': s, 't': t, 'u': u})
    snap = {'at': now, 'exp': now + EXP_DAYS * 86400, 'items': out_items}
    key = load_key()
    iv = os.urandom(12)
    ct = AESGCM(key).encrypt(iv, json.dumps(snap, ensure_ascii=False).encode(), None)
    out_path = os.path.join(DL, 'instinct-relay-memory.json')
    json.dump({'iv': base64.b64encode(iv).decode(),
               'ct': base64.b64encode(ct).decode()},
              open(out_path, 'w'))
    # self-verify: decrypt what we wrote
    o = json.load(open(out_path))
    pt = AESGCM(key).decrypt(base64.b64decode(o['iv']), base64.b64decode(o['ct']), None)
    chk = json.loads(pt.decode())
    assert chk['exp'] - chk['at'] == EXP_DAYS * 86400
    assert len(chk['items']) == len(out_items)
    json.dump(new_state, open(state_path, 'w'), ensure_ascii=False, indent=1)
    print(f'ok: {len(out_items)} items, at={now}, exp in {EXP_DAYS}d, verified')

if __name__ == '__main__':
    main()
