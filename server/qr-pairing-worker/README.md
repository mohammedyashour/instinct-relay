# instinct-pairing (QR login pairing server) - Cloudflare Workers + Durable Objects

Free-plan friendly (SQLite-backed DOs). No secrets anywhere: device tokens are random per
device, phones are identified by their own ECDSA P-256 (SHA-256, IEEE P1363 raw r||s, 64 bytes) public key (id = first 22 chars of
SHA-256 of the 65-byte uncompressed point (0x04||X||Y)). Server stores only token HASHES.

Run locally: `npm i && npx wrangler dev --port 8799`, then `node test/e2e.mjs` (36 checks).
(Rate-limit test uses your IP: wait 60 s between runs.) Deploy later: `npx wrangler deploy`.

## Contract
- `POST /pair/new` body `{browser_pub}` (b64url, 32-128 chars) -> `{sid, exp}`. QR = server URL + sid + browser_pub. 10/min/IP.
- `GET /pair/{sid}/wait` long-poll (25 s, repeat until exp) -> `{status:"pending"}` | `{status:"approved", device_token, device_id, phone_id, wrapped_key, device_name}` (delivered ONCE, then session deleted) | `{status:"expired"}`.
- `POST /pair/{sid}/approve` body `{phone_pub, wrapped_key, device_name, ts, sig}`; sig = ECDSA P-256 over
  `approve\n{sid}\n{browser_pub}\n{wrapped_key}\n{device_name}\n{ts}` (ts ms, +-60 s). Session lives 120 s, single use, burned on first valid attempt.
- Phone-signed routes (headers `x-phone-pub`, `x-ts`, `x-sig`; sig over `METHOD\nPATH\nTS\nSHA256(body)` b64url):
  `GET /devices`, `DELETE /devices/{id}` (revokes, kicks live socket), `PUT /devices/{id}/sections` `{sections:[..]}`.
- Token: 32 random bytes, 30 days, revocable, max 10 devices per phone.
- Relay (WebSocket, text frames, max 64 KB): phone `GET /relay/phone` (signed headers); site `GET /relay/site/{phone_id}` with `Authorization: Bearer <token>` (or `?t=` for browsers).
  Frames `"<deviceId>:<section>:<ciphertext>"`. Server forwards ciphertext untouched; for site frames it overrides the device id with the authenticated one. Sections `chat` (default), `health`, `memory`: frames for a section are DROPPED until the phone enables it per device.
- Errors are uniform: unknown / expired / burned / consumed sessions all return the same 404 `{"error":"invalid"}`; auth failures 401 `{"error":"unauthorized"}`; 429 `{"error":"slow_down"}`.

## Honest limits
- Tested only on local `wrangler dev` (workerd), never deployed, never with the real Android Keystore signer.
- Not tested: the 120 s expiry alarm (logic reviewed only), WebSocket hibernation wake-ups, load.
- Phone-signed requests can be replayed inside the 60 s window (GET/DELETE are idempotent; add a nonce store if wanted). The phone WebSocket auth has the same window.
- Android Keystore ECDSA P-256 needs API 33+ on some devices; fall back to ECDSA P-256 would need a verifier swap (Workers supports it) - lead to confirm for the Xiaomi 15T Pro.
- Server can't enforce the wrapped key is "right"; end-to-end confidentiality relies on the site generating its keypair in the browser and the phone wrapping to browser_pub.
- Cloudflare free-plan limits (DO requests/day, WebSocket duration) not measured.

## v1.1
See CONTRACT-v1-FROZEN.md section 'v1.1 CHANGES'. QA fixes implemented: wait secret hash, 6-digit verify code, WS token via subprotocol, approve race serialised, ts validation, body caps, phone-id format, exp check both ways, revoke-all, Host in signature, CORS allowlist. Short manual code via CodeIndex DO.
