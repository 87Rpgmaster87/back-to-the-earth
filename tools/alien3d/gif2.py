from PIL import Image, ImageDraw
import numpy as np, sys
def pix(path):
    im=Image.open(path).convert('RGBA')
    sm=np.asarray(im.resize((160,160),Image.BOX)).copy()
    a=sm[...,3]; solid=a>110
    rgb=sm[...,:3].astype(np.float32)
    rgb[solid]=np.clip(rgb[solid]*(255.0/np.maximum(a[solid,None],1)),0,255)
    rgb=np.round(rgb/16)*16
    out=np.zeros((160,160,4),np.uint8)
    out[solid,:3]=np.clip(rgb[solid],0,255); out[solid,3]=255
    p=np.pad(solid,1); nb=p[:-2,1:-1]|p[2:,1:-1]|p[1:-1,:-2]|p[1:-1,2:]
    out[nb&~solid]=(12,11,9,255)
    return Image.fromarray(out,'RGBA').resize((320,320),Image.NEAREST)
cache={}
def get(m,n,f):
    k=(m,n,f)
    if k not in cache: cache[k]=pix(f'fr/{m}_{n}_{f}.png')
    return cache[k]
frames=[]
for i in range(32):
    g=Image.new('RGBA',(640,660),(38,44,30,255))
    d=ImageDraw.Draw(g)
    for row,(m,lab,spd,ff) in enumerate([('walk','Gehen',5,(i//2)%8),('run','Rennen',26,i%8)]):
        y0=20+row*320
        d.text((8,y0-16+ (0 if row==0 else 4)),lab,fill=(220,210,180,255))
        # scrolling ground marks: show speed (side view: moves left, creature heads right)
        for x in range(-40,700,60):
            xx=(x-i*spd)%700-40
            d.rectangle([320+xx*0.46, y0+262, 320+xx*0.46+10, y0+265], fill=(58,66,44,255))
        for yy in range(-40,360,60):
            yv=(yy+i*spd)%360-20
            d.rectangle([20, y0+yv*0.85, 24, y0+yv*0.85+10], fill=(58,66,44,255))
        g.alpha_composite(get(m,'down',ff),(0,y0))
        g.alpha_composite(get(m,'right',ff),(320,y0))
    frames.append(g.convert('P',palette=Image.ADAPTIVE,colors=128))
frames[0].save('vorschau3.gif',save_all=True,append_images=frames[1:],duration=55,loop=0,disposal=2)
W=Image.new('RGB',(1280,1320))
for k,fi in enumerate((0,4,8,12)): W.paste(frames[fi].convert('RGB'),((k%2)*640,(k//2)*660))
W.save('gifcheck3.png')
# sheets for the game: rows down/up/right/left x 8, walk + run
for m in ('walk','run'):
    sh=Image.new('RGBA',(8*320,4*320),(0,0,0,0))
    for r,n in enumerate(['down','up','right','left']):
        for f in range(8): sh.alpha_composite(get(m,n,f),(f*320,r*320))
    sh.save(f'sheet_{m}.png')
