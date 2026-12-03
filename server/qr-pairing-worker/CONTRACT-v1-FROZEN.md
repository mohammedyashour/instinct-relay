# Pairing contract v1 (frozen) - ECDSA P-256

Encodings: all binary = base64url no padding. Times: ISO-8601 UTC strings in JSON (except `ts` in signed messages = epoch ms).
Phone key: ECDSA P-256, public = 65-byte uncompressed point (0x04||X||Y). Signature = 64-byte raw r||s (P1363), SHA-256. phone_id = first 22 chars of b64url(SHA-256(65-byte pub)).
Browser key: ECDH P-256 raw 65-byte point, b64url (87 chars). Generated per session in the page.

POST /pair/new  {browser_pub, sections?:["relay","chat","health","memory"]}  (sections = what the page REQUESTS; default ["relay"]; phone decides)
 -> 200 {sid(22), code(=sid, show grouped for manual entry), qr_payload:"instinctpair://v1?s=<server origin>&sid=<sid>&k=<browser_pub>", ttl_seconds:120, expires_at, exp(ms), requested_sections}
 New sid per QR rotation (no same-sid refresh). 10/min/IP -> 429 {"error":"slow_down"}.

GET /pair/{sid}/wait (long-poll 25 s, loop until expired)
 -> {status:"waiting"} | {status:"expired"} | {status:"approved", device:{id,name,sections}, device_token, phone_id, wrapped_key}  (approved delivered ONCE)
 unknown/expired/consumed -> identical 404 {"error":"invalid"}.

POST /pair/{sid}/approve (phone) {phone_pub, wrapped_key, device_name(<=64), sections:[...] (default ["relay"]), ts(ms), sig}
 sig over UTF-8: "approve
{sid}
{browser_pub}
{wrapped_key}
{device_name}
{sections}
{ts}" where {sections} = the array joined by "," with "relay" FIRST (phone sends it in that form; server uses unique(["relay",...sent]) and rejects a signature over any other order).
 -> 200 {ok:true, device_id} ; 401 bad sig/stale ts ; 404 burned/expired ; 400 malformed.

wrapped_key (ECIES, phone side): eph = new P-256 keypair; shared = ECDH(eph.priv, browser_pub);
 key = HKDF-SHA256(ikm=shared(32B), salt=UTF8(sid), info=UTF8("instinct-pair-v1"), 32 bytes);
 wrapped_key = b64u( eph_pub(65) || iv(12) || AES-256-GCM(key, iv, data_key(32B), aad=UTF8(sid)) incl. 16B tag ).
 Page: split, ECDH(browser.priv, eph_pub), same HKDF, decrypt. Data key: keep in memory by default; optional "remember this browser" = import as NON-extractable AES-GCM CryptoKey into IndexedDB. Never localStorage. Device token: same storage rule.

Phone-signed requests (headers x-phone-pub, x-ts, x-sig): sig over "METHOD\nPATH\nTS\nb64u(SHA-256(body))" (empty body = hash of empty string).
 GET /devices -> {devices:[{id,name,sections,created_at,last_seen|null,expires_at}]}
 DELETE /devices/{id} -> 204 (token dead, live socket closed 4001)
 PUT /devices/{id}/sections {sections:[...]} -> 200 {ok:true, sections}. 'relay' is always on (can't turn everything off; unlink = DELETE). chat/health/memory can all be off. Only the PHONE can change sections (browser cannot).
Browser (Bearer device token; no cookies, so no CSRF surface):
 GET /site/devices?phone={phone_id} -> {self, devices:[...same shape...]}
 DELETE /site/devices/{own id}?phone={phone_id} -> 204 (sign out this browser). Revoking OTHER devices = phone only (404 otherwise).
 401 {"error":"unauthorized"} on any token problem -> page must wipe stored key+token and return to the pairing screen.
Relay WS: /relay/site/{phone_id}?t=<token> ; frames "<section>:<ciphertext>" site->server as "x:<section>:<ct>"; server->site "<section>:<ct>". Max 64 KB. Disabled sections dropped silently.
CORS: allow-list via ALLOWED_ORIGIN var (comma list), no credentials. Deploy page and Worker with that origin set.
