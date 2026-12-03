# instinct-pairing (QR login pairing server) - Cloudflare Workers + Durable Objects

Free-plan friendly (SQLite-backed DOs). No secrets anywhere: device tokens are random per
device, phones are identified by their own ECDSA P-256 (SHA-256, IEEE P1363 raw r||s, 64 bytes) public key (id = first 22 chars of
SHA-256 of the 65-byte uncompressed point (0x04||X||Y)). Server stores only token HASHES.

Run locally: `npm i && npx wrangler dev --port 8799`, then `node test/e2e.mjs` (see test/e2e.mjs).
(Rate-limit test uses your IP: wait 60 s between runs.) Deploy later: `npx wrangler deploy`.

## Contract
See CONTRACT-v1-FROZEN.md (v1 + "v1.1 CHANGES" + v1.2). Summary: ECDSA P-256 phone-signed routes (sig over METHOD, HOST, PATH, TS, body hash); wait secret hash; 8-digit verify code; WebSocket auth via subprotocol bearer.<token>; default section "relay" only.

## Honest limits
- Tested only on local `wrangler dev` (workerd), never deployed, never with the real Android Keystore signer.
- Not tested: the 120 s expiry alarm (logic reviewed only), WebSocket hibernation wake-ups, load.
- Phone-signed requests can be replayed inside the 60 s window (GET/DELETE are idempotent; add a nonce store if wanted). The phone WebSocket auth has the same window.
- Phone signer is ECDSA P-256 (decided by lead because Keystore Ed25519 is unreliable on MIUI/HyperOS).
- Server can't enforce the wrapped key is "right"; end-to-end confidentiality relies on the site generating its keypair in the browser and the phone wrapping to browser_pub.
- Cloudflare free-plan limits (DO requests/day, WebSocket duration) not measured.

## v1.1
See CONTRACT-v1-FROZEN.md section 'v1.1 CHANGES'. QA fixes implemented: wait secret hash, 6-digit verify code, WS token via subprotocol, approve race serialised, ts validation, body caps, phone-id format, exp check both ways, revoke-all, Host in signature, CORS allowlist. Short manual code via CodeIndex DO.

## Mailbox (M2)
See MAILBOX-CONTRACT-M2.md. Tests: node test/mailbox.mjs (30 checks, ~80 s).

## FCM push (v1.3)
Optional closed-app nudges: phone registers its FCM token via signed `PUT /box/me/push`; on each cmd frame the server sends a data-only high-priority FCM message (see MAILBOX-CONTRACT-M2.md v1.3). Requires the `FCM_SA_JSON` Worker secret (Google service account JSON, set via `wrangler secret put` - never committed). Without the secret, push is skipped and the WebSocket nudge path is unchanged. Tests for the push endpoints: see the FCM block in test output; mailbox suite covers the rest.

## Accounts build (v2.0)
Browser pairing removed; Firebase account bind/recover added; bind-gated token issuance with cutover grandfathering. See CONTRACT-ACCOUNTS-v2.md. Tests: node test/accounts.mjs strict|dev (strict needs BIND_CUTOVER=0), qa/mailbox suites need the grandfather override --var BIND_CUTOVER:9999999999999.
