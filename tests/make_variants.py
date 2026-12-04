from pathlib import Path
from PIL import Image, ImageDraw, ImageEnhance
import numpy as np
import json

OUT = Path(__file__).resolve().parent / 'fixtures'
cases = []
def save(name, image, expected):
    image = image.convert('RGBA')
    a = np.asarray(image)[:, :, [2,1,0,3]]
    (OUT / f'{name}.bgra').write_bytes(a.tobytes())
    cases.append((name, expected))

for state in ('camera','aim'):
    im=Image.open(OUT/f'{state}.png').convert('RGB')
    cases.append((state,state))
    for w in (640,960,1920,2560):
        varied=im.resize((w,round(w*9/16)),Image.Resampling.BILINEAR).resize((480,270),Image.Resampling.BOX)
        save(f'{state}-resized-{w}',varied,state)
    for dx,dy in ((2,1),(-2,-2)):
        varied=Image.new('RGB',(480,270),(100,100,100))
        varied.paste(im,(dx,dy))
        save(f'{state}-shift-{dx}-{dy}',varied,state)
    save(f'{state}-dim',ImageEnhance.Brightness(im).enhance(.85),state)
    a=np.asarray(im).astype(float)
    a += np.random.default_rng(123).normal(0,8,a.shape)
    save(f'{state}-noise',Image.fromarray(np.clip(a,0,255).astype('uint8')),state)

# Real deployment screenshot supplied by the user (game viewport only).
# Its map grid plus dark UI used to be misclassified as an AP bar + battle HUD.
deployment=Image.open(OUT/'deployment.png').convert('RGB')
save('deployment',deployment,'menu')
for width in (640,960,1920,2560):
    frame=deployment.resize((width,round(width*9/16)),Image.Resampling.BILINEAR)
    save(f'deployment-resized-{width}',frame.resize((480,270),Image.Resampling.BOX),'menu')
for dx,dy in ((2,1),(-2,-2)):
    frame=Image.new('RGB',(480,270),(100,100,100)); frame.paste(deployment,(dx,dy))
    save(f'deployment-shift-{dx}-{dy}',frame,'menu')
save('deployment-dim',ImageEnhance.Brightness(deployment).enhance(.85),'menu')
noise=np.asarray(deployment).astype(float)+np.random.default_rng(123).normal(0,8,(270,480,3))
save('deployment-noise',Image.fromarray(np.clip(noise,0,255).astype('uint8')),'menu')

aim=Image.open(OUT/'aim.png').convert('RGB')
# Changing or removing the entire reticle region must not change aim detection.
for name,shape in [('no-reticle','none'),('small-reticle','small'),('melee-reticle','melee')]:
    varied=aim.copy(); draw=ImageDraw.Draw(varied)
    draw.rectangle((185,90,295,165),fill=(95,100,85))
    if shape=='small': draw.ellipse((236,130,244,138),outline=(255,140,0),width=1)
    if shape=='melee': draw.polygon([(215,145),(240,110),(265,145)],outline=(255,200,0),width=2)
    save(name,varied,'aim')
camera=Image.open(OUT/'camera.png').convert('RGB')
draw=ImageDraw.Draw(camera);draw.rectangle((185,202,295,224),fill=(95,100,85))
save('camera-no-prompt',camera,'camera')

# Post-shot regression: action text and mini-map letters can disappear.
varied=camera.copy(); draw=ImageDraw.Draw(varied)
draw.rectangle((8,144,115,154),fill=(95,100,85))
save('after-shot-no-prompt-or-map-header',varied,'camera')
for fill_end in (170,220,325):
    bar=varied.copy(); draw=ImageDraw.Draw(bar)
    draw.rectangle((170,241,328,246),fill=(145,142,135))
    if fill_end>170: draw.rectangle((170,241,fill_end,246),fill=(239,160,65))
    for x in range(189,310,20): draw.line((x,244,x,246),fill=(190,190,190))
    save(f'after-shot-ap-{fill_end}',bar,'camera')
for state in ('camera','aim'):
    hud_only=Image.open(OUT/f'{state}.png').convert('RGB')
    draw=ImageDraw.Draw(hud_only)
    draw.rectangle((185,202,295,224),fill=(95,100,85))
    draw.rectangle((8,144,115,254),fill=(95,100,85))
    draw.rectangle((165,238,333,253),fill=(95,100,85))
    draw.rectangle((215,5,265,47),fill=(95,100,85))
    save(f'{state}-hud-only',hud_only,'battle')

# Class-independent aim cues: remove the weapon prompt and vary the sight
# and shot count. These are synthetic lancer-like regression frames.
for variant in ('no-prompt','lancer','no-reticle'):
    frame=aim.copy(); draw=ImageDraw.Draw(frame)
    draw.rectangle((185,202,295,224),fill=(95,100,85))
    if variant!='no-prompt':
        draw.rectangle((185,90,295,165),fill=(95,100,85))
        draw.rectangle((229,27,250,38),fill=(15,26,35))
        draw.text((238,27),'1',fill='white')
        if variant=='lancer':
            draw.ellipse((200,96,280,174),outline=(255,150,0),width=1)
    save('aim-'+variant+'-shots-panel',frame,'aim')
    if variant=='lancer':
        save('lancer-no-prompt-dim',ImageEnhance.Brightness(frame).enhance(.85),'aim')
        for width in (640,1920):
            resized=frame.resize((width,round(width*9/16)),Image.Resampling.BILINEAR)
            save(f'lancer-no-prompt-resized-{width}',resized.resize((480,270),Image.Resampling.BOX),'aim')
        shifted=Image.new('RGB',(480,270),(100,100,100)); shifted.paste(frame,(2,-2))
        save('lancer-no-prompt-shifted',shifted,'aim')

# Synthetic negative controls; these do not substitute for in-game menu testing.
menu=Image.new('RGB',(480,270),(75,55,32));d=ImageDraw.Draw(menu)
for y in range(270): d.line((0,y,479,y),fill=(75+y//5,55+y//6,32+y//10))
d.rectangle((40,35,440,230),fill=(10,35,55))
for y in (65,100,135,170):
    d.rectangle((80,y,390,y+17),fill=(120,130,140));d.text((100,y+2),'Menu item',fill='white')
save('synthetic-menu',menu,'menu')
save('blank',Image.new('RGB',(480,270),'black'),'unknown')
save('white',Image.new('RGB',(480,270),'white'),'unknown')
(OUT/'cases.tsv').write_text(''.join(f'{name}\t{expected}\n' for name,expected in cases),encoding='utf-8')
print(f'{len(cases)} image cases prepared.')
