#!/usr/bin/env python3
"""Draw the project logo as an opaque RGB PNG without external dependencies."""
import math, struct, zlib, pathlib, json, sys
root=pathlib.Path(__file__).resolve().parent.parent
out=root/'ios/App/Assets.xcassets/AppIcon.appiconset'
out.mkdir(parents=True,exist_ok=True)
def line(x,y,ax,ay,bx,by):
    dx,dy=bx-ax,by-ay
    t=max(0,min(1,((x-ax)*dx+(y-ay)*dy)/(dx*dx+dy*dy or 1)))
    return (x-ax-t*dx)**2+(y-ay-t*dy)**2 <= 2.5**2
segments=[]
def path(points):
    segments.extend(zip(points,points[1:]))
def arc(a,b,c):
    path([((1-t)**2*a[0]+2*(1-t)*t*b[0]+t*t*c[0],(1-t)**2*a[1]+2*(1-t)*t*b[1]+t*t*c[1]) for t in [i/24 for i in range(25)]])
arc((40,24),(60,7),(80,24));arc((49,33),(60,23),(71,33))
path([(25,49),(95,49),(95,88),(25,88),(25,49)])
path([(39,49),(39,39),(81,39),(81,49)])
paper=[((39,72),(81,72)),((81,72),(81,101)),((81,101),(39,101)),((39,101),(39,72)),((48,82),(72,82)),((48,91),(65,91))]
path([(81,60),(84,60)])
size=1024
bg=(8,127,156);fg=(255,255,255)
def chunk(t,data):
    return struct.pack('>I',len(data))+t+data+struct.pack('>I',zlib.crc32(t+data)&0xffffffff)
# Work at 360 px then upscale to keep CI generation fast; supersample edges at 2x.
small=360;rows=[]
for iy in range(small):
    row=bytearray()
    for ix in range(small):
        hits=0
        for dy in (.25,.75):
            for dx in (.25,.75):
                x=(ix+dx)*120/small;y=(iy+dy)*120/small
                in_paper=39<x<81 and 72<y<101
                white=(not in_paper and any(line(x,y,*a,*b) for a,b in segments)) or any(line(x,y,*a,*b) for a,b in paper)
                hits+=white
        row.extend(int((a*(4-hits)+b*hits)/4) for a,b in zip(bg,fg))
    rows.append(row)
raw=bytearray()
for iy in range(size):
    raw.append(0);r=rows[iy*small//size]
    for ix in range(size):
        n=3*(ix*small//size);raw.extend(r[n:n+3])
png=b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',size,size,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(raw,9))+chunk(b'IEND',b'')
(out/'AppIcon.png').write_bytes(png)
(out/'Contents.json').write_text(json.dumps({'images':[{'filename':'AppIcon.png','idiom':'universal','platform':'ios','size':'1024x1024'}],'info':{'author':'xcode','version':1}}))
(out.parent/'Contents.json').write_text(json.dumps({'info':{'author':'xcode','version':1}}))
if len(sys.argv)>1:pathlib.Path(sys.argv[1]).write_bytes(png)
