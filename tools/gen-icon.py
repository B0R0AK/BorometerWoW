"""Borometer icon (TOC IconTexture, compartment, minimap button): a gauge arc in the glow ramp
around an Anton B, on a warm dark plate. 64x64 TGA. Needs Pillow."""
import math, struct, pathlib, numpy as np
from PIL import Image, ImageDraw, ImageFont
S=256
out=pathlib.Path(__file__).resolve().parent.parent/"Borometer"/"Media"
img=Image.new("RGBA",(S,S),(0,0,0,0))
# dark rounded square (warm pitch -> comb)
bg=Image.new("RGBA",(S,S),(0,0,0,0))
d=ImageDraw.Draw(bg)
d.rounded_rectangle([4,4,S-5,S-5],radius=44,fill=(0x17,0x10,0x08,255),outline=(0x3c,0x2c,0x15,255),width=6)
img.alpha_composite(bg)
# gauge arc: track + glowing fill (3/4 of the track)
cx=cy=S/2; R=92; W=16
track=Image.new("RGBA",(S,S),(0,0,0,0)); td=ImageDraw.Draw(track)
box=[cx-R,cy-R,cx+R,cy+R]
td.arc(box,135,405,fill=(0x2e,0x21,0x10,255),width=W)
img.alpha_composite(track)
fill=Image.new("RGBA",(S,S),(0,0,0,0)); fd=ImageDraw.Draw(fill)
steps=120
for i in range(steps):
    a0=135+i*(225/steps); a1=a0+225/steps+0.6
    t=i/(steps-1)
    c=(int(0xb3+(0xef-0xb3)*t),int(0x6d+(0xc0-0x6d)*t),int(0x1e+(0x78-0x1e)*t),255)
    fd.arc(box,a0,a1,fill=c,width=W)
img.alpha_composite(fill)
# B in Anton, gold gradient
font=ImageFont.truetype(str(out/"Fonts"/"Anton.ttf"),128)
mask=Image.new("L",(S,S),0); md=ImageDraw.Draw(mask)
bb=md.textbbox((0,0),"B",font=font)
w,h=bb[2]-bb[0],bb[3]-bb[1]
md.text((cx-w/2-bb[0],cy-h/2-bb[1]+6),"B",font=font,fill=255)
grad=np.zeros((S,S,4),np.uint8)
ys=np.linspace(0,1,S)[:,None]
lite=np.array([0xef,0xc0,0x78]); amber=np.array([0xc8,0x79,0x1e])
col=lite*(1-ys[...,None])+amber*ys[...,None]
grad[...,:3]=np.broadcast_to(col,(S,S,3)).astype(np.uint8)
grad[...,3]=np.array(mask)
img.alpha_composite(Image.fromarray(grad,"RGBA"))
small=img.resize((64,64),Image.LANCZOS)
a=np.array(small)
header=struct.pack("<BBBHHBHHHHBB",0,0,2,0,0,0,0,0,64,64,32,8|0x20)
(out/"icon.tga").write_bytes(header+a[...,[2,1,0,3]].tobytes())
print("ok")
