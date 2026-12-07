// Wardrobe sync (Dec 7): cosmetics follow the account. Owned items and ship skins only grow (set union).
// Worn set, selected skin and chest discount are last-write-wins by the phone's change time "at".
const ID = /^[a-z0-9_]{1,48}$/;
export const MAX_IDS = 300;
const cleanList = (a) => (Array.isArray(a) ? [...new Set(a.filter((x) => typeof x === "string" && ID.test(x)))].slice(0, MAX_IDS) : null);
export function okWardrobe(w) {
  return !!w && typeof w === "object" && cleanList(w.owned) && cleanList(w.worn) && cleanList(w.skins) && typeof w.skin === "string" && ID.test(w.skin)
    && Number.isInteger(w.discount) && w.discount >= 0 && w.discount <= 90 && Number.isFinite(w.at) && w.at >= 0 && w.at < 4e12;
}
export function mergeWardrobe(cur, inc) {
  const c = cur && Array.isArray(cur.owned) ? cur : { owned: [], worn: [], skins: [], skin: "ship_default", discount: 0, at: 0 };
  const union = (a, b) => [...new Set([...(a || []), ...(b || [])])].slice(0, MAX_IDS * 2);
  const out = { owned: union(c.owned, cleanList(inc.owned)), skins: union(c.skins, cleanList(inc.skins)), worn: c.worn, skin: c.skin, discount: c.discount, at: c.at };
  if (Math.floor(inc.at) > c.at) { out.worn = cleanList(inc.worn); out.skin = inc.skin; out.discount = inc.discount; out.at = Math.floor(inc.at); }
  if (!out.skins.includes("ship_default")) out.skins.push("ship_default");
  if (!out.skins.includes(out.skin)) out.skin = "ship_default";
  return out;
}
