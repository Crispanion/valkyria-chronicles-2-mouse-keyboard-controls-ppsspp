from pathlib import Path
from PIL import Image
import numpy as np

ROOT=Path(__file__).resolve().parents[1]
frames={name: np.asarray(Image.open(ROOT/'tests'/'fixtures'/f'{name}.png').convert('RGB')) for name in ('camera','aim')}
regions={
    'aim_label': ('aim', (220,209,35,10)),
    'camera_label': ('camera', (220,210,43,10)),
    'minimap': ('camera', (19,148,89,5)),
}
patterns={}
for key,(source,(x,y,w,h)) in regions.items():
    a=frames[source][y:y+h,x:x+w].astype(int)
    lo=a.min(axis=2); hi=a.max(axis=2)
    white=np.argwhere((lo>170)&((hi-lo)<65))
    black=np.argwhere(hi<65)
    # Uniform sampling of confidently foreground/background pixels.
    pts=[]
    for coords,expected in ((white,1),(black,0)):
        count=min(len(coords),48)
        for j in np.linspace(0,len(coords)-1,count,dtype=int):
            py,px=coords[j];pts.append((int(px),int(py),expected))
    patterns[key]=(x,y,w,h,pts)
    print(key, 'foreground',len(white),'background',len(black),'samples',len(pts))

# Name, portrait, health, ammo and morale vary. Match only the solid panel frame.
hud_coords=[(474,207),(476,209),(474,213),(476,217),(474,220),
            (375,224),(390,224),(420,224),(445,224),(472,224),
            (375,237),(390,237),(420,237),(445,237),(472,237),
            (375,246),(390,246),(420,246),(445,246),(472,246)]
for x,y in hud_coords:
    print('hud',x,y,frames['camera'][y,x].tolist(),frames['aim'][y,x].tolist())

lines=['; Generated from the two user-supplied 2560-pixel screenshots.',
       '; Recognition intentionally never samples the central crosshair.',
       'VC2Patterns() {','    return Map(']
for i,(name,(x,y,w,h,pts)) in enumerate(patterns.items()):
    rows=', '.join(f'[{px}, {py}, {expected}]' for px,py,expected in pts)
    suffix=',' if i<len(patterns)-1 else ''
    lines.append(f'        "{name}", {{X: {x}, Y: {y}, W: {w}, H: {h}, Points: [{rows}]}}{suffix}')
lines += ['    )','}']
(ROOT/'VC2-Patterns.ahk').write_text('\n'.join(lines)+'\n',encoding='utf-8')

def score(im,p):
    x,y,w,h,pts=p
    best=0
    for oy in range(-3,4):
        for ox in range(-3,4):
            pix=np.array([im[y+oy+py,x+ox+px] for px,py,_ in pts],dtype=int)
            v=pix.min(axis=1)*0.5+pix.max(axis=1)*0.5
            ex=np.array([e for _,_,e in pts])
            matches=np.where(ex==1,v>=118,v<=110)
            white=matches[ex==1].mean(); dark=matches[ex==0].mean()
            best=max(best,(white+dark)/2)
    return best
for name,im in frames.items():
    print(name,{key:round(score(im,p),3) for key,p in patterns.items()})
