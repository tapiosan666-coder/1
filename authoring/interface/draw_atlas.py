"""Draw the opening plate from the three public floors of the existing A-wing plan."""
import json
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

root = Path(__file__).resolve().parents[2]
out = root / "interface"
levels = [s for s in json.loads((root/"source/v22/map-data-integrated.json").read_text()) if s["wing"]=="A" and s["label"] in ["1F","2F","3F"]]
levels.sort(key=lambda s:s["level"])
art = Image.new("RGB",(740,760),"#101e27")
p = ImageDraw.Draw(art)
def point(x,z,level):
    return (int(311 + x*1.31+z*.8), int(480+z*.55-x*.49-level*111))
for level, floor in enumerate(levels):
    for poly in floor['floor']:
        ring=[point(x,z,level) for x,z in poly[0]]
        p.polygon(ring,fill=("#172c34","#1c353c","#24424a")[level],outline="#86afa8",width=2)
        for hole in poly[1:]:
            p.polygon([point(x,z,level) for x,z in hole],fill="#101e27",outline="#547678")
    for item in floor["items"]:
        if item["kind"]!='店舗': continue
        for poly in item["geometry"]:
            for ring in poly:
                p.line([point(x,z,level) for x,z in ring],fill=("#35525b","#47666b","#72958f")[level],width=1)
    for polygon in floor['public']:
        for ring in polygon:
            p.line([point(x,z,level) for x,z in ring],fill=("#56716b","#8ca696","#dbb97a")[level],width=2)
art.save(out/'atrium-section.png',optimize=True)
im=Image.new("RGB",(1920,1080),"#101e27")
im.paste(art,(1050,142))
d=ImageDraw.Draw(im)
font=str(root/'assets/NotoSansCJKjp-Regular.otf')
def line(text,xy,size,color):
    d.text(xy,text,font=ImageFont.truetype(font,size),fill=color,anchor='ls')
d.line([(152,356),(189,337),(226,356),(189,376),(152,356),(152,369),(189,389),(226,369)],fill='#e9c184',width=3)
line("FIND", (142,504),106,'#f4f1e7')
line("YOURSELF", (142,636),106,'#f4f1e7')
d.line([(150,698),(604,698)],fill='#64817f',width=2)
line("館内を準備しています",(148,756),29,'#c5d5ce')
im.save(out/'opening.png',optimize=True)
