"""Build original overhead guard atlases and seamless depot concrete. Requires Pillow.

Each guard cell is 128 px, drawn at 64 world pixels in Godot, facing right.
Rows: idle, walk, punch, armed idle, armed walk, recoil, hit, fallen.
Eight frames per row; origin stays at (64, 64). Weapons are separate.
"""
from pathlib import Path
import math
import random
from PIL import Image, ImageDraw, ImageFilter, ImageChops

ROOT = Path(__file__).resolve().parents[1] / 'assets' / 'art'
ROOT.mkdir(parents=True, exist_ok=True)
S = 4
INK = '#171d1b'

def frame(row, frame_index):
    im = Image.new('RGBA', (64*S, 64*S))
    d = ImageDraw.Draw(im)
    phase = frame_index / 8 * math.tau
    walk = row in (1, 4)
    armed = row in (3, 4, 5)
    stride = math.sin(phase) * 4 if walk else 0
    breath = math.sin(phase) * .55 if row in (0, 3) else 0
    kick = math.sin(frame_index / 7 * math.pi) if row in (2, 5, 6) else 0
    shift = -kick * (2 if row == 5 else 1.4 if row == 6 else 0)
    def box(x0,y0,x1,y1,fill,r=0,outline=None,w=1):
        xy = tuple(round(v*S) for v in (x0+32+shift,y0+32,x1+32+shift,y1+32))
        if r:
            d.rounded_rectangle(xy, radius=round(r*S), fill=fill, outline=outline, width=round(w*S))
        else:
            d.rectangle(xy, fill=fill, outline=outline, width=round(w*S))
    def ellipse(x0,y0,x1,y1,fill,outline=None,w=1):
        d.ellipse(tuple(round(v*S) for v in (x0+32+shift,y0+32,x1+32+shift,y1+32)),fill=fill,outline=outline,width=round(w*S))
    # Boots alternate along the facing axis; torso and aiming pivot stay fixed.
    for side, step in ((-1,stride),(1,-stride)):
        y = side*6
        box(-15+step,y-3,-6+step,y+3,INK,2)
        box(-13+step,y-2,-6+step,y+2,'#333a32',1)
        box(-13+step,y-2,-11+step,y+2,'#6b7058',.5)
    # Broad jacket, shoulder caps, and a compact armored back.
    box(-11,-11-breath,9,11+breath,INK,6)
    box(-10,-10-breath,7,10+breath,'#7d8262',5)
    box(-8,-8,2,8,'#505b45',2)
    box(-9,-7,-6,7,'#a1a184',1)
    box(-4,-9,0,9,'#a5a487',.7)
    box(-6,-5,1,5,'#404b3d',1)
    for y in (-3,1):
        box(-5,y,0,y+1,'#69745a')
    # Hands are large enough to read at the actual camera scale.
    for side in (-1,1):
        y=side*(11+breath)
        extend = kick*15 if row==2 and side==1 else 0
        handx = 12 if armed else 7
        box(-2,y-3,handx+extend,y+3,INK,2.5)
        box(-1,y-2,handx-3+extend,y+2,'#909271',2)
        ellipse(handx-3+extend,y-2.5,handx+2+extend,y+2.5,'#c6b08c',INK,.7)
    # Muted identification patch, helmet shell and bright upper rim.
    box(0,-14,4,-11,'#d7c596',.5)
    ellipse(-3,-8,13,8,INK)
    ellipse(-2,-7,12,7,'#8f9674')
    ellipse(-1,-6,9,5,'#a9ad88')
    box(8,-6,13,6,'#3d493c',2)
    box(10,-5,13,5,'#667258',1)
    box(0,-5,2,5,'#c0bf99',.6)
    ellipse(3,-4,5,-2,'#d3d0a9')
    if row==7:
        # Fallen guard: splayed, flattened, still recognizably the same equipment.
        im = im.rotate(32, resample=Image.Resampling.BICUBIC)
        im = im.resize((64*S, round(48*S)), Image.Resampling.LANCZOS)
        fallen=Image.new('RGBA',(64*S,64*S))
        fallen.alpha_composite(im,(0,8*S))
        im=fallen
    return im.resize((128,128), Image.Resampling.LANCZOS)

atlas=Image.new('RGBA',(1024,1024))
outline=Image.new('RGBA',atlas.size)
for row in range(8):
    for col in range(8):
        cell=frame(row,col)
        atlas.alpha_composite(cell,(col*128,row*128))
        mask=cell.getchannel('A').point(lambda v: 255 if v>90 else 0)
        outer=mask.filter(ImageFilter.MaxFilter(5))
        edge=ImageChops.subtract(outer,mask.filter(ImageFilter.MinFilter(3)))
        shape=Image.new('RGBA',cell.size,(0,0,0,0))
        shape.paste((0,0,0,255),(0,0),outer)
        shape.paste((230,238,222,255),(0,0),edge)
        outline.alpha_composite(shape,(col*128,row*128))
atlas.save(ROOT/'guard_atlas.png')
outline.save(ROOT/'guard_outline.png')

# Separate rifle: 32 x 12 world units, aligned along +X.
im=Image.new('RGBA',(128,48))
d=ImageDraw.Draw(im)
def rect(b,c): d.rectangle(tuple(round(x*4) for x in b),fill=c)
rect((1,3,10,9),INK); rect((1,4,7,8),'#776e51')
rect((7,2,22,9),INK); rect((8,3,21,7),'#636d62')
rect((10,3,20,4),'#acb09a'); rect((15,7,18,11),'#242e29')
rect((21,4,31,7),'#202b28'); rect((22,4,30,5),'#939b87')
rect((11,1,13,3),'#b8bba4'); rect((28,3,30,4),'#b8bba4')
im.save(ROOT/'carbine.png')

# Seamless, very low contrast aggregate; slab boundaries are drawn in the world.
rng=random.Random(7341)
im=Image.new('RGB',(256,256))
pixels=im.load()
for y in range(256):
    for x in range(256):
        n=rng.randrange(-3,4)
        pixels[x,y]=(43+n,47+n,42+n)
im=im.convert('RGBA')
d=ImageDraw.Draw(im)
for _ in range(650):
    x,y=rng.randrange(256),rng.randrange(256)
    d.point((x,y),fill=rng.choice([(52,56,47,255),(33,39,33,255)]))
im.save(ROOT/'concrete.png')
print('Generated guard atlases (64 aligned frames), carbine, and concrete in', ROOT)
