"""Cuts the avatar out of the pictures of art/booth.luau: b_<pose>-1.png before white, -0 before black. python art/booth_cut.py <folder>"""
import numpy as np, sys, os
from PIL import Image
d=os.path.join(os.environ["TEMP"],"clone-shots"); out=sys.argv[1]
ims=[]
for p in "hero rush yay hammer bow".split():
    w,b=(np.asarray(Image.open(f"{d}/b_{p}-{k}.png").convert("RGB").rotate(90,expand=True)).astype(float) for k in (1,0))
    W,B=w[20,20],b[20,20]; a=1-((w-b)/np.maximum(W-B,1)).mean(2); a=np.clip((a-.03)/.94,0,1)
    c=np.clip((b-B*(1-a[...,None]))/np.maximum(a[...,None],.02),0,255)
    im=Image.fromarray(np.dstack([c,a*255]).astype("uint8"),"RGBA"); print(p,im.size,W,B,im.getchannel("A").point(lambda v:255 if v>20 else 0).getbbox()); im.save(f"{out}/{p}.png")
    bg=Image.new("RGBA",im.size,(60,160,240,255)); bg.alpha_composite(im); ims.append(bg.resize((360,int(360*im.height/im.width))))
s=Image.new("RGB",(1800,ims[0].height))
for i,q in enumerate(ims): s.paste(q.convert("RGB"),(i*360,0))
s.save(f"{out}/all.png")
