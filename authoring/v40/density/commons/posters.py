"""Original, two-tone linocut plates for the commissioned concourse displays (Pillow)."""
import math,random
from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
S=384; H=256
font='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
bold='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
ja='/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc'
palette={'coffee':('#3a352c','#dfc59b','#bd6746','COFFEE SERVICE','焙煎と器'), 'press':('#26384a','#e7d8b6','#dc6a48','PAPER EDITIONS','紙と装丁'), 'domestic':('#373c39','#e2d8c1','#638b8b','OBJECT STUDIES','暮らしの器'), 'botany':('#294738','#e4e1c4','#b79563','THE FIELD HERBARIUM','緑の標本室'), 'textile':('#503c45','#e6c6b1','#996978','CLOTH & CUT','布と仕立て'), 'collection':('#344a55','#e8d9b5','#db9176','WRAPPING WORKS','包装サービス'), 'sound':('#2c3c4b','#d1dfdb','#c47454','LISTENING ROOM','音のある暮らし'), 'play':('#30554e','#e6dbb1','#b65232','CLUB EQUIPMENT','スポーツと遊び'), 'harvest':('#48503b','#e6d8b1','#b94e36','AT THE MARKET','旬の収穫')}
palette.update({'cosmetic':('#5d4746','#e8d6cc','#b27a76','COLOR STUDIES','肌といろどり'),'footwear':('#3f4144','#e2d7bc','#bc825a','SHOE WORKSHOP','靴の仕立て'),'tabletop':('#35535d','#ebe0b7','#c76e58','TABLETOP CLUB','卓上あそび')})
def build(sites,path):
    sheet=Image.new('RGB',(S*10,H*math.ceil(len(sites)/10)),'#222220')
    fonts={i:ImageFont.truetype(bold if i in (16,24) else font,i) for i in [10,12,16,24]}
    jf=ImageFont.truetype(ja,25,index=0)
    for i,r in enumerate(sites):
        typ=r['program']; ink,paper,accent,name,jp=palette[typ]; im=Image.new('RGB',(S,H),paper); d=ImageDraw.Draw(im)
        d.rectangle((8,8,S-9,H-9),outline=ink,width=1)
        d.rectangle((15,15,179,238),fill=ink)
        rng=random.Random(r['seed'])
        def oval(x,y,rx,ry,c):d.ellipse((x-rx,y-ry,x+rx,y+ry),fill=c)
        if typ in ('botany','harvest'):
            for j in range(7):
                base=rng.randrange(40,155);t=rng.randrange(48,138)
                d.line((94,218,base,t),fill=paper,width=3)
                if typ=='harvest':
                    oval(base,t,15,14,accent);d.arc((base-4,t-15,base+7,t-5),70,280,fill=paper,width=2)
                else:
                    for k in range(4):
                        m=k*.21; x=base*(1-m)+94*m;y=t*(1-m)+218*m
                        d.polygon([(x,y),(x-18,y-5),(x-27,y-26),(x-10,y-19)],fill=accent if j%3 else paper)
                        d.polygon([(x,y),(x+15,y-4),(x+24,y-21),(x+7,y-12)],fill=paper)
        elif typ=='coffee':
            for j in range(3):
                d.arc((60+j*20,53,81+j*20,110),85,273,fill=paper,width=2)
            d.pieslice((41,90,137,181),0,180,fill=paper);d.arc((120,118,152,150),255,115,fill=paper,width=6)
            d.ellipse((39,118,139,132),fill=accent);d.line((42,190,143,190),fill=accent,width=4)
        elif typ in ('domestic','sound','play'):
            for j in range(3):
                x=65+j*34;y=148-j*14
                if typ=='domestic':
                    d.polygon([(x-6,y-42),(x+7,y-42),(x+5,y-31),(x+18,y-10),(x+11,y+26),(x-10,y+26),(x-17,y-8),(x-6,y-30)],fill=(paper,accent,paper)[j])
                else:
                    d.ellipse((x-23,y-24,x+23,y+24),outline=accent if j%2 else paper,width=5)
                    for k in range(3):d.arc((x-19+k*4,y-20,x+19-k*4,y+20),30,200,fill=paper,width=1)
        elif typ=='textile':
            for j in range(7):
                points=[(30+18*j+7*math.sin(y*.047+j*.35),y) for y in range(52,202,4)]
                d.line(points,fill=accent if j%2 else paper,width=7)
        else:
            for j in range(4):
                x=30+j*27;y=155-j*15
                d.polygon([(x,y),(x+30,y-34),(x+40,y-31),(x+30,y+28)],fill=accent if j%2 else paper)
                d.line((x,y+2,x+25,y+31),fill=paper,width=2)
        d.text((196,34),r['wing']+'  /  '+r['floor']+'    ·    '+str(i+1).zfill(3),font=fonts[12],fill=ink)
        d.line((196,63,360,63),fill=ink,width=2)
        d.text((195,74),jp,font=jf,fill=ink)
        d.text((196,118),name,font=fonts[12],fill=ink)
        words=r['title'].split()
        for j,word in enumerate(words[:3]):d.text((196,154+j*18),word,font=fonts[16],fill=ink)
        d.line((196,225,357,225),fill=accent,width=4)
        for j in range(1000):
            x=rng.randrange(16,178);y=rng.randrange(16,237)
            if rng.random()<.45:d.point((x,y),fill=paper if rng.random()<.32 else ink)
        sheet.paste(im,(i%10*S,i//10*H))
    sheet.save(path)
