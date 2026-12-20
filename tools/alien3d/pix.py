from PIL import Image
import numpy as np, sys
out_gif, out_sheet = sys.argv[1], sys.argv[2]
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
frames=[]; names=['down','right','up','left']
sheet=Image.new('RGBA',(8*320,4*320),(0,0,0,0))
for f in range(8):
    g=Image.new('RGBA',(640,640),(38,44,30,255))
    for k,n in enumerate(names):
        sp=pix(f'fr/{n}_{f}.png')
        g.alpha_composite(sp,((k%2)*320,(k//2)*320))
        sheet.alpha_composite(sp,(f*320,['down','up','right','left'].index(n)*320))
    frames.append(g.convert('P',palette=Image.ADAPTIVE,colors=128))
frames[0].save(out_gif,save_all=True,append_images=frames[1:],duration=110,loop=0,disposal=2)
sheet.save(out_sheet)
W=Image.new('RGB',(1280,1280))
for i,fi in enumerate((0,2,4,6)): W.paste(frames[fi].convert('RGB'),((i%2)*640,(i//2)*640))
W.save('/tmp/r3d/gifcheck2.png')
