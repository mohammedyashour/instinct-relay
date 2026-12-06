// Coins ledger (Dec 6): separate from points. Two grow-only counters per account, earned and spent, each max-merged.
// Trust-the-phone for now: one sync may raise "earned" by at most `cap`, so a tampered phone cannot mint a huge
// balance in one call (a real fix needs server-checked game results). Spent can never exceed earned.
export const COIN_SYNC_CAP_DEFAULT = 2000;
export const okCoinInt = (n) => Number.isInteger(n) && n >= 0 && n <= 1e9;
export function mergeCoins(cur, inc, cap = COIN_SYNC_CAP_DEFAULT) {
  const c = cur && Number.isInteger(cur.earned) && Number.isInteger(cur.spent) ? cur : { earned: 0, spent: 0 };
  const earned = Math.min(Math.max(c.earned, inc.earned), c.earned + cap);
  const spent = Math.min(Math.max(c.spent, inc.spent), earned);
  return { earned, spent, total: earned - spent, clamped: inc.earned > earned };
}
