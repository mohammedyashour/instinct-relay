# Mailbox contract M2 (frozen v1) - per-phone mailbox on the pairing Worker

Same origin/host, same phone-signed scheme as pairing: headers x-phone-pub, x-ts, x-sig; sig = ECDSA P-256/SHA-256 raw r||s over "METHOD\nHOST\nPATH\nTS\nb64u(SHA-256(body))" (PATH only, no query). phone_id = first 22 chars of b64u(SHA-256(65-byte pub)). One Durable Object per phone_id holds devices + mailbox (same DO as pairing).
Server stores ONLY opaque ciphertext. Frames are b64url strings (JSON {"frame": "..."}), recommended content = counter(8)||iv(12)||AES-256-GCM, AAD per lead's spec; server never parses them.

## Token
POST /account/assistant-token (phone-signed) -> 200 {assistant_token}  (shown ONCE; server stores SHA-256 only; re-issue kills the old one; 10 issues/hour/IP)
DELETE /account/assistant-token (phone-signed) -> 204 (revoke)
Assistant data key: generated on the PHONE, never sent to the server. User carries token + key as one blob to the assistant (agreed).
Token scope: ONLY /box/{phone_id}/cmd (POST), /box/{phone_id}/reply (GET) + /reply/ack (POST), /box/{phone_id}/mem (GET), for its own phone. Not devices, not relay, not deletion.

## Phone side (signed)
GET  /box/me/cmd?after=N&wait=S   -> {messages:[{seq,frame,ts}], next}; wait = long-poll seconds (max 20, 0 = immediate). Max 50 per call.
POST /box/me/ack {upto}           -> deletes commands with seq <= upto
POST /box/me/reply {frame}        -> {ok, seq}
PUT  /box/me/mem  (header x-version: integer >= 1, strictly increasing) body {data} -> 200 | 409 {error:"stale_version", current}
GET  /box/me/mem                  -> {version, data, updated} | 404
DELETE /account                   -> 204 DELETE-MY-DATA: devices, tokens, commands, replies, memory, closes all sockets
Wake-up nudge: if the phone has the /relay/phone WebSocket open, the server sends text "!cmd:<seq>" when a command arrives (hibernation: costs nothing while idle).

## Assistant side (Authorization: Bearer <assistant_token>)
POST /box/{phone_id}/cmd {frame} -> {ok, seq}
GET  /box/{phone_id}/reply?after=N&wait=S -> {messages, next}
POST /box/{phone_id}/reply/ack {upto}
GET  /box/{phone_id}/mem -> {version, data, updated}
Errors: bad/missing token 401 {"error":"unauthorized"} (identical whether the phone exists or not); 400 malformed; 429 {"error":"slow_down"|"mailbox_full"}; 409 stale mem.

## Limits (per phone)
frame <= 87,400 b64url chars (= 64 KB raw); 200 pending per direction; total stored <= 8 MB; mem <= 1,000,000 chars (~730 KB raw), one slot; message TTL 7 days (alarm GC); assistant 60 req/min per phone; per-IP 300 box req/min, 300 phone req/min.

## Free-plan budget (Cloudflare free: 100k Worker requests/day, 100k DO requests/day, DO duration 13,000 GB-s/day)
A parked long-poll keeps the DO billed for its whole duration (~20 s x 128 MB = 2.5 GB-s). 1 phone polling nonstop at 20 s = ~3,500 polls/day = ~9,000 GB-s: one phone nearly eats the daily duration budget. RECOMMENDATION: phone uses (a) the hibernating WebSocket nudge when foreground/connected, plus (b) WorkManager/short polls (wait=0, every 5-15 min) in background; use wait=20 only while the user is actively chatting. The assistant side should poll replies with wait=0 at 5-10 s only while a conversation is active.

## v1.3 - FCM closed-app nudge (additive, optional)
- `PUT /box/me/push` (phone-signed) body `{"push_token": "<fcm registration token>"}` registers or rotates the token. 10-512 chars, `[A-Za-z0-9_:.-]` only. Stored in the phone's PhoneAccount DO.
- `DELETE /box/me/push` (phone-signed) unregisters. 204.
- On every accepted a2p cmd frame the server sends, in addition to the WebSocket `!cmd:<seq>` nudge, an FCM HTTP v1 **data-only** message, `android.priority=HIGH`, `data {"type":"cmd_nudge","seq":"<seq>"}` - no content, no notification block. The phone fetches the frame from `GET /box/me/cmd` as usual.
- FCM 404 / UNREGISTERED: server deletes the stored token and stops pushing until re-registration.
- Server auth: service account JSON in Worker secret `FCM_SA_JSON`; RS256 JWT -> OAuth token cached in DO storage. If the secret is unset, push is silently skipped (WebSocket path unchanged).
- App should re-PUT on `onNewToken` and after pairing.
