"""Typeset illustrations for twelve workshop publications, twelve seasons and the market.
The B1 directional signs keep their original text and UV layout, its editorial slots use the new plates."""
import sys
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont,ImageOps
ROOT=Path(__file__).resolve().parents[3]
out=Path(sys.argv[1]);out.mkdir(parents=True,exist_ok=True)
masters=Image.open(Path(__file__).with_name('makers.webp')).convert('RGB')
side=masters.width//3
plates=[masters.crop(((i%3)*side,(i//3)*side,(i%3+1)*side,(i//3+1)*side)) for i in range(6)]
jp=str(ROOT/'assets/NotoSansCJKjp-Regular.otf')
roman='/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf'
sans='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
cards=[
 ('FIBRE','紙のおくゆき','製本工房で、紙をすくう。',0),('WRAP','包む手しごと','ひと折りごとの手ざわり。',0),
 ('ALMANAC','週末の小さな庭','果樹の枝先を訪ねて。',2),('BAKE','季節の焼き菓子','窯から届く、今日のおやつ。',1),
 ('HARVEST','今朝の収穫','果実が色づくころ。',2),('SECONDS','秒を刻む機構','輪列に向かう、職人の目。',3),
 ('BOTANY','香りを育てる','葉と枝のあいだの仕事。',2),('TERRACE','庭の喫茶室','湯気を待つひととき。',5),
 ('SHAPES','うつわと手ざわり','土から一杯のうつわへ。',4),('BOUND','版と余白','一冊の本を綴じる。',0),
 ('TRAIL','森と街の手帖','果樹の根元を歩く。',2),('LEAVES','茶葉の味わい','一煎目の香りをひらく。',5)]
seasonal=[
 ('KILN','陶の小径','春の手仕事市',4),('WEAVE','夏の織り市','夏の工房を訪ねて',0),('FORM','うつわの秋市','秋の手仕事市',4),('BOUND','冬の手製本市','冬の造本室',0),
 ('BLOOM','苺の焼き菓子','春の市場',1),('PRESS','夏みかんの果汁','夏の市場',2),('PEAR','洋梨の収穫','秋の市場',2),('BAKE','林檎とシナモン','冬の市場',1),
 ('BLOOM','花時計の仕組み','春の時計室',3),('SUN','夏の日の長さ','夏の時計室',3),('HOURS','秋の夜長','秋の時計室',3),('ORBIT','星を刻む時計','冬の時計室',3)]
paper=['#f4e6ca','#eadbc3','#ece7ce','#183d46','#eed7bf','#f2e7ca']
inks=['#342d29','#462d24','#254636','#fff1cc','#392e2a','#344537']
lines=['PAPER & INK','OVEN & GRAIN','THE ORCHARD','CLOCK STUDIO','CLAY & FIRE','STEAM & LEAF']

def text(draw,xy,word,font,height,colour):
    draw.text(xy,word,fill=colour,font=ImageFont.truetype(font,height),anchor='lt')

def plate_sheet(program):
    atlas=Image.new('RGB',(2048,960))
    for i,(en,title,note,art) in enumerate(program):
        tile=Image.new('RGB',(512,320),paper[art]);ink=inks[art];g=ImageDraw.Draw(tile)
        # Negative space protects the title on the small in-world shelves. Artwork remains
        # at the same UV footprint as the previous pictograph.
        image=ImageOps.fit(plates[art],(253,304),centering=(.48 if i%2 else .54,.39))
        tile.paste(image,(251,8))
        text(g,(15,23),lines[art],sans,13,ink);g.line((15,50,230,50),fill=ink,width=2)
        text(g,(14,86),en,roman,min(42,int(252/max(1,len(en)) *1.35)),ink)
        size=min(29,int(218/len(title)))
        text(g,(14,151),title,jp,size,ink);text(g,(15,203),note,jp,15,ink)
        g.line((15,264,230,264),fill=ink,width=1);text(g,(15,280),'MARKET EDITIONS',sans,13,ink)
        atlas.paste(tile,(512*(i%4),320*(i//4)))
    return atlas

plate_sheet(cards).save(out/'prints.png')
plate_sheet(seasonal).save(out/'seasons.png')
market=ROOT/'assets/v40/density/basement/market-editions.png'
atlas=Image.open(market).convert('RGB')
for i,art in [(1,2),(3,2),(4,1),(11,2)]:
    x=i%2*1024;y=i//2*320
    img=ImageOps.fit(plates[art],(347,314),centering=(.6,.42))
    atlas.paste(img,(x+674,y+3))
atlas.save(market)
