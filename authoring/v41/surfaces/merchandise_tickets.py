"""Original shelf-edge and room tickets for the registered display fixtures."""
from pathlib import Path
import json
from PIL import Image, ImageDraw, ImageFont
from retail_marks import MARKS, lines, ROOT, FONT

DRAWINGS = {
 "computer":("M15 25 L76 21 L74 61 L17 66 Z M18 68 L76 64 L89 72 L31 80 L9 76 Z","M22 32 L69 29 L67 55 L24 59 Z M38 70 L55 68"),
 "screen":("M10 24 L88 24 L88 64 L10 64 Z M45 66 L55 66 L55 76 L68 77 L68 81 L32 81 L32 77 L45 76 Z","M15 29 L83 29 L83 58 L15 58 Z"),
 "speaker":("M30 17 L71 20 L69 84 L27 81 Z","M38 34 Q39 23 49 25 Q61 26 60 35 Q60 44 48 43 Q39 41 38 34 Z M35 60 Q36 47 49 48 Q65 51 62 63 Q61 75 47 73 Q35 71 35 60 Z"),
 "watch":("M41 12 L62 13 L65 30 Q78 37 73 61 L62 68 L58 87 L38 85 L36 68 Q23 63 26 42 L35 32 Z","M36 41 Q47 31 64 39 L65 58 Q51 69 35 60 Z M48 43 L48 53 L57 58"),
 "tart":("M17 56 Q47 41 84 53 L76 73 Q49 84 26 74 Z M23 49 Q23 32 40 33 Q45 23 57 31 Q73 29 78 46 Q47 38 23 49 Z","M28 56 Q49 61 74 53 M32 63 L37 71 M45 63 L49 74 M58 62 L59 71"),
 "sandwich":("M12 60 L59 26 L86 54 L80 71 L39 79 L13 71 Z","M20 60 L43 68 L79 55 M19 67 L41 73 L79 63 M35 52 L57 35"),
}
COLORS = {
 "bakery":("#572f24","#f3e4c6","#a95028"),
 "audio":("#253d46","#e3e9df","#457e80"),
 "devices":("#263d54","#e5e8e3","#476c90"),
 "room":("#28473f","#ece6cf","#977642"),
}
fnt={}
def face(size,bold=True,serif=False):
    k=size,bold,serif
    if k not in fnt:
        family='Serif' if serif else 'Sans'
        weight='Bold' if bold else 'Regular'
        fnt[k]=ImageFont.truetype(str(FONT/f'Noto{family}CJK-{weight}.ttc'),size,index=0)
    return fnt[k]

def art(key,row):
    room=not row['reference_price_yen']
    food=key in ['bread','tart','sandwich']
    sound=key.startswith('audio') or key=='speaker'
    ink,stock,accent=COLORS['room' if room else 'bakery' if food else 'audio' if sound else 'devices']
    img=Image.new('RGB',(640,320),stock)
    d=ImageDraw.Draw(img)
    d.polygon([(0,0),(145,0),(119,205),(0,225)],fill=ink)
    d.polygon([(0,206),(121,187),(119,205),(0,225)],fill=accent)
    motif=({'pc14':'computer','pc16':'computer','tablet':'mobile','phone':'mobile','tv1':'screen','tv2':'screen','work':'computer','cinema':'cinema','kitchen':'cafe','bread':'food'}.get(key, 'electronics' if sound and key!='speaker' else key))
    paths=DRAWINGS[motif] if motif in DRAWINGS else MARKS[motif]
    for i,outline in enumerate(paths):
        for path in lines(outline):
            coords=[(10+x*1.2,25+y*1.2) for x,y in path]
            if i:d.line(coords,fill=ink,width=3,joint='curve')
            else:d.polygon(coords,fill=stock)
    def txt(x,y,t,size,fill=ink,bold=True,serif=False):
        d.text((x,y),t,font=face(size,bold,serif),fill=fill,anchor='lm')
    # Type sizing is based on the footprint of the physical labels. The
    # bilingual model and specification accompany the first-read Japanese name.
    txt(162,51,row['label'],44,serif=food)
    txt(164,112,row['model'],30)
    d.line((164,144,613,144),fill=accent,width=3)
    txt(164,173,row['spec'],22,bold=False)
    if room:
        d.rectangle((0,229,640,319),fill=ink)
        # Each already-labelled department gets an inventory strip showing
        # what the adjacent demonstration actually contains.
        display={'cinema':['screen','speaker','furniture'],
                 'kitchen':['cafe','home','restaurant'],
                 'work':['computer','mobile','furniture']}[key]
        for j,symbol in enumerate(display):
            item=DRAWINGS[symbol] if symbol in DRAWINGS else MARKS[symbol]
            x=92+j*163
            for plate,description in enumerate(item):
                for outline in lines(description):
                    coords=[(x+.95*u,226+.9*v) for u,v in outline]
                    if plate:d.line(coords,fill=ink,width=2,joint='curve')
                    else:d.polygon(coords,fill=stock)
    else:
        txt(30,255,'¥'+row['reference_price_yen'],60,accent)
        txt(395,250,'参考価格',26,bold=False)
        d.line((28,290,610,290),fill=accent,width=1)
        txt(395,303,'展示用サンプル',16,bold=False)
    return img

def build():
    data=json.loads((ROOT/'source/v294/product-cards.json').read_text())['cards']
    sheet=Image.new('RGB',(2560,1600),'#ece5d2')
    for key,row in data.items():
        u,v,w,h=row['region']
        sheet.paste(art(key,row),(round(u*2560),round(v*1600)))
    sheet.save(ROOT/'assets/v294/art/product-cards.png',compress_level=7)
    print(f'{len(data)} existing reference prices / department tickets rendered')
if __name__=='__main__':build()
