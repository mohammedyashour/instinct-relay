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

## Coins ledger (Dec 6, additive to the wallet route)
- Same route POST /account/wallet. Optional body field coins:{earned, spent} (ints 0..1e9; absent = coins untouched).
  Response always carries coins:{earned, spent, total, clamped}. Coins are a separate currency from points: earned by playing
  games, spent in the store (Cherry Phoenix unlock 1000 coins). No conversion points <-> coins.
- Merge: earned and spent each max-merge; one sync may raise earned by at most COIN_SYNC_CAP (default 2000, env var),
  extra is clamped (clamped:true) and arrives on later syncs; spent is capped at earned. Trust-the-phone for now.
- Stored in the UidIndex DO under key "c1". Pure merge logic: src/coins.js (test/coins.mjs).

## Points wallet (Dec 6)
- POST /account/wallet {total, lifetime, updatedAt} (phone-signed; ints 0..1e9, updatedAt ms) ->
  200 {ok, total, lifetime, updatedAt} = authoritative state after merge. 403 {"error":"account_required"}
  when the phone is not bound to a uid (no writes). 400 on bad body. One wallet per uid, in the UidIndex DO.
  Merge: lifetime (earned) and spent (= lifetime - total, sent implicitly) both only grow and each max-merges;
  returned total = lifetime - spent. So spending sticks (a spend is never resurrected by a later sync), and the
  returned total can be LOWER than the phone's local total when another phone spent more. The client must adopt
  the returned total as is. Limit: earnings made on two phones at the same time overlap (max, not sum), so the
  smaller concurrent earning can be lost.
