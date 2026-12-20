from PIL import Image, ImageDraw, ImageFont
FONT=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",18)
import numpy as np
def pix(path,px=160):
    im=Image.open(path).convert('RGBA')
    sm=np.asarray(im.resize((px,px),Image.BOX)).copy()
    a=sm[...,3]; solid=a>110
    rgb=sm[...,:3].astype(np.float32)
    rgb[solid]=np.clip(rgb[solid]*(255.0/np.maximum(a[solid,None],1)),0,255)
    rgb=np.round(rgb/16)*16
    out=np.zeros((px,px,4),np.uint8)
    out[solid,:3]=np.clip(rgb[solid],0,255); out[solid,3]=255
    p=np.pad(solid,1); nb=p[:-2,1:-1]|p[2:,1:-1]|p[1:-1,:-2]|p[1:-1,2:]
    out[nb&~solid]=(12,11,9,255)
    return Image.fromarray(out,'RGBA')
modes=[('idle','Lauern',8),('sniff','Schnüffeln',8),('attack','Angriff',8),('scratch','Kratzen',8),('roar','Brüllen',8),('hit','Treffer',4),('death','Tod',8),('run','Rennen',8)]
C=4; cell=300
frames=[]
cache={}
def get(m,f):
    k=(m,f)
    if k not in cache:
        src=f'fr2/{m}_right_{f}.png' if m!='run' else f'fr/run_right_{f}.png'
        cache[k]=pix(src).resize((cell,cell),Image.NEAREST)
    return cache[k]
for i in range(16):
    g=Image.new('RGBA',(C*cell,2*cell),(38,44,30,255)); d=ImageDraw.Draw(g)
    for j,(m,lab,n) in enumerate(modes):
        x,y=(j%C)*cell,(j//C)*cell
        if m=='death': f=min(i//2,n-1)
        elif m=='hit': f=(i//2)%n if (i//2)<n else 3
        else: f=(i if m=='run' else i//2)%n
        g.alpha_composite(get(m,f),(x,y))
        d.text((x+8,y+8),lab,fill=(230,220,190,255),font=FONT)
    frames.append(g.convert('P',palette=Image.ADAPTIVE,colors=160))
frames[0].save('vorschau_anim.gif',save_all=True,append_images=frames[1:],duration=70,loop=0,disposal=2)
W=Image.new('RGB',(C*cell,4*cell))
for k,fi in enumerate((4,10)): W.paste(frames[fi].convert('RGB'),(0,k*2*cell))
W.save('animcheck.png')
