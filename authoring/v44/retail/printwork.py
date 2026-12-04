"""Original paper jackets, spines and section graphics for actual 3D book stock and shop architecture."""
from pathlib import Path
import math, sys
from PIL import Image,ImageDraw,ImageFont,ImageOps
ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/'authoring/v43/retail'))
from programs import PROGRAMS
SERIF='/usr/share/fonts/opentype/noto/NotoSerifCJK-Regular.ttc'
SANS='/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc'
def font(size,bold=False):return ImageFont.truetype(SANS if bold else SERIF,size,index=0)
titles=['岬ゆきの列車','橙の丘','蘭の標本室','夜明けの二艘','果実と焼菓子','銅のやかん','織りと色彩','白い尾根','秋の書架','町角の灯','星図のつくり方','珊瑚の庭','葦原の鳥','時を刻む道具','空を渡る街','土を挽く人']
roman=['COASTAL EXPRESS','CITRUS FIELD','BOTANICAL ROOM','FIRST TIDE','BAKE NOTES','KITCHEN STUDIES','WOVEN MATTER','THE WHITE RIDGE','AFTERNOON SHELVES','CORNER SHOP','CONSTELLATIONS','REEF JOURNAL','HERON AT DUSK','TIME PIECES','AIRBORNE CITY','AT THE WHEEL']
ink=['#203742','#2b443b','#394937','#203a4d','#673932','#57483b','#595069','#263a44','#513c38','#3e4158','#252a40','#28424d','#3f4939','#4c392f','#35434d','#593e31']
paper=['#efe4c9','#e1cfaa','#eee6d1','#dae3dd','#f5d6a5','#e2d3b1','#ecd5c5','#cad3dd']
def covers(scratch):
    image=Image.open(Path(__file__).with_name('book-art.webp')).convert('RGB')
    atlas=Image.new('RGB',(2048,2048))
    for i in range(32):
        n=(i*5)%16;base=Image.new('RGB',(256,512),paper[i%8]);d=ImageDraw.Draw(base)
        col=ink[n];cream=paper[i%8]
        x=n%4*image.width/4;y=n//4*image.height/4
        art=image.crop((int(x+3),int(y+3),int(x+image.width/4-3),int(y+image.height/4-3)))
        style=(i//4+i//16)%4
        if style==0:
            base.paste(ImageOps.fit(art,(238,242)),(9,43));d.text((11,12),roman[n],font=font(13,True),fill=col)
            d.text((10,298),titles[n],font=font(27),fill=col);d.line((12,346,239,346),fill=col,width=2)
        elif style==1:
            base.paste(ImageOps.fit(art,(256,390)),(0,0));d.rectangle((15,14,63,333),fill=cream)
            for j,c in enumerate(titles[n]):d.text((24,26+j*33),c,font=font(25),fill=col)
            d.rectangle((0,341,256,386),fill=col);d.text((12,352),roman[n],font=font(14,True),fill=cream)
        elif style==2:
            d.rectangle((0,0,256,390),fill=col);base.paste(ImageOps.fit(art,(196,191)),(30,68))
            d.text((17,18),'澄 叢 書   /   '+f'{i+1:02d}',font=font(13),fill=cream)
            d.text((14,284),titles[n],font=font(26),fill=cream);d.text((17,347),roman[n],font=font(13,True),fill=cream)
        else:
            base.paste(ImageOps.fit(art,(256,282)),(0,110));d.text((12,11),titles[n],font=font(25,True),fill=col)
            d.text((14,76),roman[n],font=font(13),fill=col);d.line((13,65,235,65),fill=col,width=2)
        d.rectangle((0,390,256,415),fill=cream if style==2 else col);d.text((12,393),'小径出版   ·   KOMICH I EDITIONS'.replace('H I','HI'),font=font(11),fill=col if style==2 else cream)
        d.rectangle((0,416,256,511),fill=col if i%5 else cream)
        spine=Image.new('RGB',(408,40),col if i%5 else cream);ds=ImageDraw.Draw(spine);sc=cream if i%5 else col
        ds.line((8,4,8,36),fill=sc,width=2);ds.text((18,1),titles[n],font=font(22),fill=sc);ds.text((291,10),f'小径  {i+1:02}',font=font(14),fill=sc)
        base.paste(spine.resize((252,90),Image.Resampling.LANCZOS),(2,419))
        atlas.paste(base,((i%8)*256,(i//8)*512))
    atlas.save(scratch/'jackets.png')
aisles=[('青果市場','ORCHARD / FRESH PRODUCE','#335147','#dfb86e'),('鮮魚','FISH COUNTER / ON ICE','#2d535e','#c5d9cd'),('パン工房','BREAD LAB / BAKED DAILY','#704d39','#efd69c'),('デリカテッセン','SEASONAL DELI / PREPARED FOOD','#645044','#ebc9a0'),('お茶と珈琲','TEA & COFFEE / ROASTERY','#473a36','#bfd0ad'),('食料雑貨','THE PANTRY / DRY GOODS','#5d5546','#d9d2b2'),('生乳とチーズ','COLD STORE / DAIRY','#475f67','#e6dfc4'),('精肉','BUTCHER / FRESH CUTS','#6c4345','#ebc3a7')]
def directories(scratch):
    panels=[(v[1],v[2],v[5],v[6])for v in PROGRAMS.values()]+aisles
    atlas=Image.new('RGB',(2048,1024),'#efe8d9')
    for idx,(name,en,dark,trim) in enumerate(panels):
        tile=Image.new('RGB',(512,128),dark);d=ImageDraw.Draw(tile)
        d.rectangle((3,3,508,124),outline=trim,width=1);d.text((21,14),name,font=font(39),fill='#fff2d9')
        d.text((24,81),en,font=font(15,True),fill=trim)
        cx,cy=459,64
        # Small engraved utensil, ingredient or merchandise seal.
        d.ellipse((cx-28,cy-28,cx+28,cy+28),outline=trim,width=2)
        for k in range(24):
            a=k*math.tau/24;d.line((cx+31*math.cos(a),cy+31*math.sin(a),cx+35*math.cos(a),cy+35*math.sin(a)),fill=trim,width=1)
        if idx in (23,25,27):
            d.line((450,83,468,44),fill='#fae9c4',width=3)
            for m in range(3):
                y=55+m*7;d.ellipse((447+m*2,y,458+m*2,y+6),fill=trim);d.ellipse((461+m*2,y-4,470+m*2,y+2),fill=trim)
        elif idx==24:
            d.ellipse((438,54,473,72),fill=trim);d.polygon([(442,63),(435,52),(435,73)],fill=trim);d.ellipse((466,58,469,61),fill=dark)
        else:
            d.text((cx,cy),f'{idx+1:02}',font=font(20),fill=trim,anchor='mm')
        atlas.paste(tile,(idx%4*512,idx//4*128))
    tile=Image.new('RGB',(512,128),'#efe5d0');d=ImageDraw.Draw(tile)
    d.rectangle((5,5,507,122),outline='#836d50',width=2)
    d.text((19,11),'本日の珈琲と焼き菓子',font=font(27),fill='#513f35')
    d.text((21,57),'ハンドドリップ   480',font=font(18,True),fill='#59493e')
    d.text((263,57),'季節の焼菓子   360',font=font(18,True),fill='#59493e')
    d.text((20,94),'BREWED TO ORDER      /      ROAST & PASTRY',font=font(14,True),fill='#5e7163')
    atlas.paste(tile,(3*512,7*128));atlas.save(scratch/'directories.png')
if __name__=='__main__':
    scratch=Path(sys.argv[1]);covers(scratch);directories(scratch)
