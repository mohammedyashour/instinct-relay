# Accounts build (v2.0) - FROZEN with the lead, Dec 3 2026

Supersedes browser pairing (v1) server-side. Mailbox (M2) contract unchanged except where noted.

## Removed (all 404)
GET /, /pairing.html, /pair/*, /site/*, /relay/site/*, /devices*. Browser device records are swept
on first touch per phone DO; lingering site sockets are closed (4001). PAIR/CODES DO classes stay
declared but unrouted.

## New routes (all phone-signed like every phone route)
- POST /account/bind {id_token} -> 200 {ok, uid, email}. 401 invalid token. 403 {"error":"email_not_verified"}
  (unverified email/password). 409 {"error":"bound_elsewhere"} (phone already on another uid).
  409 {"error":"device_limit","max":5} (uid already has 5 phones). Idempotent on same uid.
- POST /account/recover {id_token} -> 200 {ok, uid, email, moved_from:N}. Every other phone on the
  uid is tombstoned (storage wiped, sockets closed 4002, all its later signed requests -> 410
  {"error":"account_moved"}). 401/403 same as bind.
- GET /account -> {bound, email, created}. Read-only; never materializes an account.
- id_token travels in the request body only and is NEVER stored. Server stores uid + email only.

## Firebase verification (no SDK)
Google JWKS endpoint (cached per cache-control, cap 6 h), alg=RS256 + kid in set, signature,
iss=https://securetoken.google.com/<project>, aud=<project>, exp>now, iat<=now+60s,
auth_time<=now+60s, sub non-empty, provider in {google.com, password}, email_verified required
for password. Project id in Worker var FIREBASE_PROJECT.

## Bind-gated token issuance
POST /account/assistant-token -> 403 {"error":"account_required"} for post-cutover unbound phones.
Grandfathered (no bind needed): bound phones, phones holding a live token, phones created before
Worker var BIND_CUTOVER (unix ms, set at deploy), which covers all pre-accounts phones.
DELETE /account also unbinds the phone from its uid index.

## Hardening (QA M1/M2/lows)
- M1: unknown phone ids cause ZERO storage writes; mailbox tables are created lazily on first
  authenticated write. Phone-side routes 404 for accounts that do not exist.
- M2: per-socket limit 30 messages/10 s, then close 1008.
- wipe/tombstone call storage.deleteAlarm(); long-poll waiters drop their callback on timeout.
