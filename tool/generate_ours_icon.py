#!/usr/bin/env python3
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter
ROOT=Path(__file__).resolve().parents[1]; A=ROOT/"assets"; A.mkdir(parents=True,exist_ok=True); N=1024
base=Image.new("RGBA",(N,N),(8,7,14,255)); glow=Image.new("RGBA",(N,N),(0,0,0,0)); d=ImageDraw.Draw(glow)
d.ellipse((80,90,940,930),fill=(72,40,100,55)); glow=glow.filter(ImageFilter.GaussianBlur(160)); base=Image.alpha_composite(base,glow)
def bez(a,b,c,d,n=260):
 out=[]
 for i in range(n+1):
  t=i/n;u=1-t;out.append((u**3*a[0]+3*u*u*t*b[0]+3*u*t*t*c[0]+t**3*d[0],u**3*a[1]+3*u*u*t*b[1]+3*u*t*t*c[1]+t**3*d[1]))
 return out
draw=ImageDraw.Draw(base)
draw.line(bez((30,470),(200,180),(520,210),(670,420)),fill=(87,56,115,55),width=26)
draw.line(bez((60,870),(430,1020),(700,600),(990,80)),fill=(87,56,115,48),width=28)
paths=[bez((90,560),(65,270),(430,240),(570,420)),bez((570,420),(710,570),(260,790),(180,570)),bez((180,570),(145,450),(350,420),(600,350)),bez((600,350),(470,510),(370,650),(240,690)),bez((240,690),(490,730),(660,320),(900,180)),bez((900,180),(780,420),(620,630),(570,760)),bez((570,760),(490,875),(320,850),(365,735)),bez((365,735),(470,790),(655,610),(790,420))]
halo=Image.new("RGBA",(N,N),(0,0,0,0)); hd=ImageDraw.Draw(halo)
for p in paths: hd.line(p,fill=(215,164,94,135),width=34)
base=Image.alpha_composite(base,halo.filter(ImageFilter.GaussianBlur(17)))
mask=Image.new("L",(N,N),0); md=ImageDraw.Draw(mask)
for p in paths: md.line(p,fill=255,width=20)
metal=Image.new("RGBA",(N,N),(0,0,0,0)); pix=metal.load()
cols=[(122,77,34),(255,229,174),(202,148,73),(255,240,202),(146,90,39)]
for y in range(N):
 t=y/N*4; ix=min(3,int(t)); f=t-ix; col=tuple(int(cols[ix][k]*(1-f)+cols[ix+1][k]*f) for k in range(3))
 for x in range(N):
  if mask.getpixel((x,y)): pix[x,y]=(*col,255)
base=Image.alpha_composite(base,metal).convert("RGB")
base.save(A/"ours_launcher_master.webp",quality=95,method=6); base.save(A/"ours_launcher_master.png",optimize=True)
print("OURS icon artwork generated")
