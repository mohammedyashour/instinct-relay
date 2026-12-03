"""Reference client for the Instinct (assistant) side of the phone mailbox.
Needs: pip install cryptography requests.  Contract: MAILBOX-CONTRACT-M2.md.

Blob the user carries once from the phone (proposed format, lead to confirm):
  "instinct-assistant1:" + b64url(JSON {"v":1,"server":"https://...","phone_id":"...","token":"...","key":"<b64url 32 bytes>"})
Frame (opaque to the server): b64url( counter(8, big-endian) || iv(12) || AES-256-GCM(key, iv, plaintext, aad) )
AAD (ASSUMPTION, matches the lead's "instinct-frame-v1|device|section|direction|counter" shape):
  "instinct-frame-v1|mailbox|<cmd|reply>|<a2p|p2a>|<counter decimal>"
Counters are per direction, strictly increasing; the receiver persists the last accepted counter and drops replays.
"""
import base64, json, os, struct, time
import requests
from cryptography.hazmat.primitives.ciphers.aead import AESGCM

def b64u(b): return base64.urlsafe_b64encode(b).rstrip(b"=").decode()
def unb64u(s): return base64.urlsafe_b64decode(s + "=" * (-len(s) % 4))

def aad(section, direction, counter): return f"instinct-frame-v1|mailbox|{section}|{direction}|{counter}".encode()

def seal(key, section, direction, counter, plaintext):
    iv = os.urandom(12)
    ct = AESGCM(key).encrypt(iv, plaintext, aad(section, direction, counter))
    return b64u(struct.pack(">Q", counter) + iv + ct)

def open_frame(key, section, direction, frame):
    raw = unb64u(frame)
    counter = struct.unpack(">Q", raw[:8])[0]
    return counter, AESGCM(key).decrypt(raw[8:20], raw[20:], aad(section, direction, counter))

class Mailbox:
    """state_path stores {"send": last counter sent, "recv": last reply counter accepted, "reply_seq": last server seq acked}."""
    def __init__(self, blob, state_path="mailbox_state.json"):
        assert blob.startswith("instinct-assistant1:")
        d = json.loads(unb64u(blob.split(":", 1)[1]))
        self.server, self.phone_id, self.token = d["server"].rstrip("/"), d["phone_id"], d["token"]
        self.key = unb64u(d["key"]); assert len(self.key) == 32
        self.state_path = state_path
        self.st = json.load(open(state_path)) if os.path.exists(state_path) else {"send": 0, "recv": 0, "reply_seq": 0}
        self.h = {"authorization": "Bearer " + self.token}

    def _save(self): json.dump(self.st, open(self.state_path, "w"))

    def send_command(self, obj):
        """Encrypt + post one command (JSON-able). Returns the server seq."""
        self.st["send"] += 1; self._save()  # persist BEFORE sending: a counter is never reused
        frame = seal(self.key, "cmd", "a2p", self.st["send"], json.dumps(obj, ensure_ascii=False).encode())
        r = requests.post(f"{self.server}/box/{self.phone_id}/cmd", json={"frame": frame}, headers=self.h, timeout=30)
        if r.status_code == 429: raise RuntimeError("mailbox full or rate limited: " + r.text)
        r.raise_for_status(); return r.json()["seq"]

    def poll_replies(self, wait=0):
        """Fetch, decrypt, replay-check and ack new replies. wait=0 for short polls (free-plan friendly)."""
        r = requests.get(f"{self.server}/box/{self.phone_id}/reply", params={"after": self.st["reply_seq"], "wait": wait}, headers=self.h, timeout=wait + 30)
        r.raise_for_status(); j = r.json(); out = []
        for m in j["messages"]:
            try:
                counter, pt = open_frame(self.key, "reply", "p2a", m["frame"])
            except Exception:
                continue  # tampered / wrong key: skip, never crash
            if counter <= self.st["recv"]: continue  # replay
            self.st["recv"] = counter; out.append(json.loads(pt))
        if j["messages"]:
            self.st["reply_seq"] = j["next"]; self._save()
            requests.post(f"{self.server}/box/{self.phone_id}/reply/ack", json={"upto": j["next"]}, headers=self.h, timeout=30)
        return out

    def read_memory(self):
        """Latest memory snapshot (plaintext bytes) + version, or None. Snapshot sealed by the phone with section 'mem', direction 'p2a'."""
        r = requests.get(f"{self.server}/box/{self.phone_id}/mem", headers=self.h, timeout=30)
        if r.status_code == 404: return None
        r.raise_for_status(); j = r.json()
        _, pt = open_frame(self.key, "mem", "p2a", j["data"]); return j["version"], pt

if __name__ == "__main__":
    import sys
    mb = Mailbox(open(sys.argv[1]).read().strip())
    if len(sys.argv) > 2: print("seq", mb.send_command({"text": " ".join(sys.argv[2:])}))
    print(mb.poll_replies(wait=0))
