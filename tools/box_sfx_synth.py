# Original synthesis (no samples used): all 8 box cues are generated from sine/noise math, so there is no third-party licence.
import numpy as np, wave, sys
SR=44100
rng=np.random.default_rng(7)
def t(d): return np.arange(int(SR*d))/SR
def env(n,a=0.005,r=0.1,hold=None):
    e=np.ones(n); na=max(1,int(a*SR)); nr=max(1,int(r*SR))
    e[:na]=np.linspace(0,1,na); e[-nr:]*=np.linspace(1,0,nr); return e
def expdec(x,k): return np.exp(-k*x)
def lp(x,fc):
    a=np.exp(-2*np.pi*fc/SR); y=np.zeros_like(x); s=0.0
    for i,v in enumerate(x): s=(1-a)*v+a*s; y[i]=s
    return y
def marimba(f,d=0.5,amp=1.0):
    x=t(d); y=np.sin(2*np.pi*f*x)*expdec(x,7)+0.35*np.sin(2*np.pi*f*4*x)*expdec(x,18)+0.1*np.sin(2*np.pi*f*10*x)*expdec(x,40)
    return amp*y*env(len(x),0.002,0.05)
def bell(f,d=1.0,amp=1.0):
    x=t(d); y=sum(a*np.sin(2*np.pi*f*r*x)*expdec(x,k) for r,a,k in [(1,1,4),(2.76,.5,6),(5.4,.3,9),(8.93,.15,14)])
    return amp*y*env(len(x),0.002,0.08)
def harp(f,d=0.9,amp=1.0):
    x=t(d); y=np.sin(2*np.pi*f*x)*expdec(x,3.5)+0.3*np.sin(2*np.pi*2*f*x)*expdec(x,5)
    return amp*y*env(len(x),0.003,0.05)
def pad(f,d,amp=1.0):
    x=t(d); y=sum(np.sin(2*np.pi*f*r*x+p) for r,p in [(1,0),(1.003,1),(0.997,2),(2,0.5)])/4
    return amp*y*env(len(x),0.15,0.4)
def brass(f,d,amp=1.0):
    x=t(d); y=sum(np.sin(2*np.pi*f*k*x)/k for k in range(1,7))
    e=np.minimum(1,x/0.06)*expdec(x,1.5); return amp*y*e*env(len(x),0.01,0.12)*0.4
def place(buf,s,at):
    i=int(at*SR); n=min(len(s),len(buf)-i); buf[i:i+n]+=s[:n]
def norm(y,peak=0.8):
    y=y-np.mean(y); m=np.max(np.abs(y)); return y/m*peak
def save(name,y):
    y=norm(y); y=np.clip(y,-1,1)
    w=wave.open(f'/tmp/bs/{name}.wav','wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes((y*32767).astype('<i2').tobytes()); w.close()
# 1 tap: soft wooden tok
x=t(0.18); y=np.sin(2*np.pi*(260-300*x)*x)*expdec(x,30)+0.4*np.sin(2*np.pi*620*x)*expdec(x,45)+0.15*lp(rng.normal(size=len(x)),3000)*expdec(x,80)
save('box_tap',y*env(len(x),0.001,0.04))
# 2 rattle loop: 3 wood blocks, rising pitch, exactly 0.5s with decay inside loop
buf=np.zeros(int(0.5*SR)); 
for k,(f,at) in enumerate([(520,0.0),(620,0.125),(540,0.25),(660,0.375)]):
    s=marimba(f,0.12,1)*expdec(t(0.12),6); place(buf,s,at)
    place(buf,0.25*lp(rng.normal(size=int(0.02*SR)),4000)*expdec(t(0.02),90),at)
buf[-int(0.004*SR):]*=np.linspace(1,0,int(0.004*SR)); save('box_rattle_loop',buf)
# 3 pop: cork pop + airy whoosh
x=t(0.45); pop=np.sin(2*np.pi*(180+900*np.exp(-x*60))*x)*expdec(x,35)
air=lp(rng.normal(size=len(x)),5000)*np.minimum(1,x/0.03)*expdec(x,7)*0.5
save('box_pop',(pop+air)*env(len(x),0.001,0.1))
# 4 shimmer: rising pentatonic glissando bells/harp
buf=np.zeros(int(1.4*SR)); notes=[784,988,1175,1319,1568,1760,2093,2349,2637]
for i,f in enumerate(notes): place(buf,bell(f,0.9,0.6),0.04*i); place(buf,harp(f/2,0.7,0.35),0.04*i)
place(buf,lp(rng.normal(size=int(0.9*SR)),7000)*np.linspace(0.03,0,int(0.9*SR)),0.0)
save('box_burst_shimmer',buf[:int(1.4*SR)]*env(len(buf),0.002,0.3))
# 5 everyday: 3 note marimba/celesta C-E-G(+C)
buf=np.zeros(int(1.2*SR))
for i,f in enumerate([523.25,659.25,783.99]): place(buf,marimba(f,0.6),0.14*i); place(buf,0.5*bell(f*2,0.5,0.4),0.14*i)
place(buf,marimba(1046.5,0.8),0.42); place(buf,0.4*bell(2093,0.7,0.4),0.42)
save('box_reveal_everyday',buf*env(len(buf),0.002,0.25))
# 6 premium: 5 note brass+harp+choir pad, warm
buf=np.zeros(int(1.5*SR)); seq=[392,523.25,659.25,783.99,1046.5]
for i,f in enumerate(seq):
    at=0.12*i; place(buf,brass(f,0.5,0.7),at); place(buf,harp(f,0.9,0.6),at)
[place(buf,pad(ff,1.3,a),0.1) for ff,a in [(261.63,0.6),(392,0.5),(523.25,0.4)]]
place(buf,bell(2093,1.0,0.35),0.6)
save('box_reveal_premium',buf*env(len(buf),0.002,0.35))
# 7 idle twinkle: very soft bell, ~1.5 s long loopable
buf=np.zeros(int(1.5*SR)); place(buf,bell(1760,0.9,0.5),0.0); place(buf,bell(2349,0.7,0.3),0.18); place(buf,bell(2093,0.7,0.2),0.4)
save('box_idle_twinkle',buf*0.5)
# 8 whoosh: short soft slide
x=t(0.35); n=rng.normal(size=len(x)); y=lp(n,2500)-lp(n,300)
y*=np.sin(np.pi*np.clip(x/0.35,0,1))**1.5; save('card_whoosh',y)
