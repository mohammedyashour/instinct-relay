# Memory snapshot (restore path)

What it is: mem_snapshot.py builds the encrypted Instinct Relay memory snapshot (AES-256-GCM) from items.json and uploads happen outside this script.

Files:
- mem_snapshot.py (this repo): code only, no secrets.
- items.json and .memstate.json: user facts and change times. Not in the repo (personal data). Backup copy: /downloads/ks/memsnap/ (temporary storage, best effort). Rebuild items.json from the user's current facts if lost; .memstate.json can be recreated empty (all items then get a fresh timestamp).
- The AES-256 key is a vault login: "Relay memory snapshot AES-256 key" (password field). The relay file token is the vault login "Relay file token (Drive relay)".

Run:
1. tools vault write-file --name 'Relay memory snapshot AES-256 key' --key password --return-channel whatsapp (the user must allow sandbox use once)
2. MEMSNAP_KEY_FILE=<returned path> MEMSNAP_DIR=<dir with items.json> python3 tools/memsnap/mem_snapshot.py
3. Delete the vault file afterwards.

Do not rotate the key without a matching client release: installed apps use the existing key.
