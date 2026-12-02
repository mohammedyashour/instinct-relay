from PIL import Image, ImageDraw
OR=(232,140,60);DK=(196,100,34);CR=(253,235,208);PK=(240,170,160);EY=(40,30,30);GOLD=(240,190,40)
def fox(mood,level,px=400):
    S=4; im=Image.new('RGBA',(200*S,200*S),(0,0,0,0)); d=ImageDraw.Draw(im)
    def ov(a,b,c,e,f): d.ellipse([a*S,b*S,c*S,e*S],fill=f)
    def poly(pts,f): d.polygon([(x*S,y*S) for x,y in pts],fill=f)
    def ln(a,b,c,e,col,w): d.line([a*S,b*S,c*S,e*S],fill=col,width=int(w*S))
    def arc(a,b,c,e,s,sw,col,w): d.arc([a*S,b*S,c*S,e*S],s,s+sw,fill=col,width=int(w*S))
    if level>=5: poly([(72,118),(128,118),(150,188),(50,188)],(190,60,50))
    ov(128,112,192,172,OR); ov(168,140,194,170,CR)
    ov(65,112,135,192,OR); ov(80,128,120,186,CR); ov(70,180,96,196,DK); ov(104,180,130,196,DK)
    poly([(48,74),(58,6),(96,52)],OR); poly([(152,74),(142,6),(104,52)],OR)
    poly([(58,62),(62,24),(84,54)],PK); poly([(142,62),(138,24),(116,54)],PK)
    ov(35,40,165,136,OR); ov(55,84,145,136,CR)
    if level>=3:
        d.rounded_rectangle([46*S,50*S,154*S,62*S],radius=6*S,fill=(14,122,95)); ov(96,52,104,60,(255,255,255))
    if level>=6: poly([(78,46),(78,20),(90,33),(100,14),(110,33),(122,20),(122,46)],GOLD)
    for x in (72,128):
        if mood==1: arc(x-11,76,x+11,96,200,140,EY,4)
        elif mood==3: arc(x-11,74,x+11,94,20,140,EY,4)
        else:
            r=8 if mood==2 else 9; ov(x-r,82-r,x+r,82+r,EY); ov(x+0,76,x+6,82,(255,255,255))
    if mood==2:
        ln(58,74,84,66,EY,4); ln(142,74,116,66,EY,4); ov(64,92,72,104,(120,190,235))
    ov(94,96,106,104,EY)
    if mood==0: arc(88,100,112,120,20,140,EY,3.5)
    elif mood==1:
        d.pieslice([84*S,102*S,116*S,130*S],0,180,fill=(170,50,50)); ov(93,116,107,127,PK)
    elif mood==2: arc(88,112,112,128,200,140,EY,3.5)
    else: d.ellipse([96*S,108*S,104*S,116*S],outline=EY,width=3*S)
    if level>=2:
        d.rounded_rectangle([60*S,128*S,140*S,148*S],radius=9*S,fill=(255,255,255))
        for i in range(8):
            for j in range(2):
                if (i+j)%2==0:
                    x=64+i*9.5;y=131+j*8; d.rectangle([x*S,y*S,(x+6)*S,(y+6)*S],fill=(0,0,0))
        poly([(112,144),(132,144),(138,172),(118,168)],(255,255,255)); ln(116,152,132,154,(0,0,0),3); ln(118,162,134,164,(0,0,0),3)
    if level>=4:
        ln(92,148,100,162,(190,60,50),4); ln(108,148,100,162,(190,60,50),4); ov(90,158,110,178,GOLD); ov(95,163,105,173,(255,225,120))
    return im.resize((px,px),Image.LANCZOS)
