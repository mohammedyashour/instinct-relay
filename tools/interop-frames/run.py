import os, subprocess, json, struct, sys
sys.path.insert(0, "/tmp/fx")
from instinct_mailbox import seal, open_frame, b64u, unb64u
key = os.urandom(32)
txt = json.dumps({"type":"say","ts":1,"text":"\u0645\u0631\u062d\u0628\u0627 \u064a\u0627 \u0645\u0639\u0644\u0645"}, ensure_ascii=False).encode()
f1 = seal(key,"cmd","a2p",1,txt); f2 = seal(key,"cmd","a2p",2,b'{"type":"ping"}')
f5 = seal(key,"cmd","a2p",5,b'{"type":"ping","n":5}')
bad = bytearray(unb64u(f5)); bad[-1] ^= 1; tampered = b64u(bytes(bad))
f3_wrongdir = seal(key,"cmd","p2a",3,b'x')       # wrong direction
f4_wrongsec = seal(key,"reply","a2p",4,b'x')     # wrong section
f6_big = seal(key,"cmd","a2p",6,b'{"type":"ping","n":6}')
lines = [b64u(key)] + [f"{l}\t{s}\t{f}" for l,s,f in [
 ("ok1","cmd",f1),("ok2","cmd",f2),("replay1","cmd",f1),("older_after_5?","cmd",f1),
 ("tampered","cmd",tampered),("wrongdir","cmd",f3_wrongdir),("wrongsection","cmd",f4_wrongsec),
 ("ok5","cmd",f5),("reorder_old6_after5_ok","cmd",f6_big),("replay5","cmd",f5)]]
open("/tmp/fx/in.txt","w").write("\n".join(lines))
print(subprocess.run(["java","-cp","/tmp/fx/cls","com.instinct.relay.FrameHarness","/tmp/fx/in.txt","/tmp/fx/out.txt"],capture_output=True,text=True))
out = [l.split("\t") for l in open("/tmp/fx/out.txt",encoding="utf-8").read().splitlines()]
res = {l[0]: l[1] for l in out if l[0] not in ("SEAL",)}
P=F=0
def ok(c,m):
    global P,F
    P+=c; F+=(not c); print("PASS" if c else "FAIL", m)
ok(json.loads(res["ok1"])["text"]==json.loads(txt)["text"], "Java opens Python frame (Arabic text intact)")
ok(res["ok2"]=='{"type":"ping"}', "Java opens counter 2")
ok(res["replay1"]=="DROP" and res["older_after_5?"]=="DROP", "replay of counter 1 dropped")
ok(res["tampered"]=="DROP", "tampered tag dropped")
ok(res["wrongdir"]=="DROP", "wrong direction (AAD) dropped")
ok(res["wrongsection"]=="DROP", "wrong section (AAD) dropped")
ok(res["ok5"]=='{"type":"ping","n":5}', "counter jump 2 to 5 accepted (gaps fine)")
ok(res["reorder_old6_after5_ok"]=='{"type":"ping","n":6}', "counter 6 after 5 accepted")
ok(res["replay5"]=="DROP", "replay of counter 5 dropped")
ok(res["NOT_ALLOWED"]=="DROP", "section removed on the phone: frame dropped even though valid")
seals=[l[1] for l in out if l[0]=="SEAL"]; last=0
for i,s in enumerate(seals):
    c,pt=open_frame(key,"reply","p2a",s); j=json.loads(pt)
    ok(c>last and j["n"]==i and j["t"]=="\u0645\u0631\u062d\u0628\u0627", f"Python opens Java reply {i} (counter {c}, Arabic intact)"); last=c
print(f"{P} passed, {F} failed"); sys.exit(1 if F else 0)
