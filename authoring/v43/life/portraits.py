"""Original, transparent paint layers for the existing CC0-derived fitted heads."""
import math
from pathlib import Path
from PIL import Image,ImageDraw,ImageFilter

root=Path(__file__).resolve().parents[3]
for edition in ("hazel","silver","amber","rose"):
    base=Image.open(root/"assets/v42/life/portrait.png").convert("RGBA").resize((768,768),Image.Resampling.LANCZOS)
    n=768
    def xy(x,y):return ((x+.085)/.17*n,(1.755-y)/.19*n)
    def line(d,points,col,w):d.line([xy(x,y) for x,y in points],fill=col,width=w,joint="curve")
    glaze=Image.new("RGBA",base.size);g=ImageDraw.Draw(glaze)
    for s in (-1,1):
        x,y=xy(.047*s,1.668)
        g.ellipse([x-56,y-23,x+56,y+23],fill={"rose":(198,101,94,41),"amber":(174,101,72,33),"silver":(161,99,78,25),"hazel":(196,113,88,31)}[edition])
    base=Image.alpha_composite(glaze.filter(ImageFilter.GaussianBlur(13)),base)
    g=ImageDraw.Draw(base)
    for s in (-1,1):
        if edition=="silver":
            for y in [1.681,1.686]:
                line(g,[(s*.044,y+.0015),(s*.051,y),(s*.058,y+.001)],(121,83,70,107),2)
            line(g,[(s*.020,1.651),(s*.026,1.641),(s*.026,1.632)],(136,93,78,80),2)
            line(g,[(s*.016,1.713),(s*.033,1.716),(s*.048,1.713)],(146,130,113,150),5)
        elif edition=="amber":
            for i in range(16):
                x=s*(.025+((i*31)%25)*.001); y=1.67+math.sin(i*3.8)*.005
                px,py=xy(x,y);g.ellipse((px,py,px+2.8,py+2.8),fill=(130,87,65,125))
        elif edition=="rose":
            line(g,[(s*.046,1.695),(s*.050,1.697),(s*.053,1.699)],(59,41,46,180),3)
    base.resize((384,384),Image.Resampling.LANCZOS).save(root/f"assets/v43/life/{edition}.png")
    # An alternate original eyelid drawing. The same face, gaze and profile
    # blend to this image for brief, individually phased blinks in Godot.
    closed=base.copy()
    for side in (-1,1):
        clip=Image.new("L",closed.size);maskdraw=ImageDraw.Draw(clip)
        x0,y0=xy(side*.009,1.7055);x1,y1=xy(side*.059,1.686)
        maskdraw.rectangle([min(x0,x1),min(y0,y1),max(x0,x1),max(y0,y1)],fill=255)
        # The base mesh includes pale sclera beneath the painted open eye.
        # Give the lid its own opaque skin, otherwise the white remains on a blink.
        tones={"silver":(220,182,161,255),"hazel":(207,163,134,255),
               "amber":(205,157,127,255),"rose":(220,175,151,255)}
        closed.paste(tones[edition],mask=clip.filter(ImageFilter.GaussianBlur(7)))
        draw=ImageDraw.Draw(closed)
        lash=[(side*(.015+i*.035/24),1.694-.003*math.sin(math.pi*i/24)+.002*(i/24)) for i in range(25)]
        line(draw,lash,(77,51,48,228),5)
        line(draw,[(x,y+.0021)for x,y in lash[2:-2]],(167,115,91,85),2)
    closed.resize((384,384),Image.Resampling.LANCZOS).save(root/f"assets/v43/life/{edition}-closed.png")
