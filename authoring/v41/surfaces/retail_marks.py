"""Paint the 480 registered tenant signs onto their existing eight UV sheets.

The 23 original trade cuts are drawn as vector paths. Store names, Japanese
departments, UV rectangles, geometry and colliders come from the game catalog.
Only the baked lettering is distributed; no font program is bundled.
"""
from functools import lru_cache
from pathlib import Path
import json
import math
import os
from PIL import Image, ImageDraw, ImageFont
from fontTools.pens.basePen import BasePen
from fontTools.svgLib.path import parse_path

ROOT = Path(__file__).resolve().parents[3]
FONT = Path(os.environ.get("NOTO_CJK_FONTS", "/usr/share/fonts/opentype/noto"))
SIGNS = ROOT / "assets/v17/signs"
S = 2

# Paths in 100 × 100. Broad filled silhouettes and a small second printing
# plate read from farther down a corridor than a uniform circular monogram.
# Each engraving follows the profile of a real object sold at that counter.
MARKS = {
 "apparel": (
  "M33 15 L43 11 L50 16 L57 11 L67 15 L83 42 L74 49 L66 40 L71 83 Q51 93 29 83 L34 40 L26 49 L17 42 Z",
  "M39 14 L48 35 L40 44 L36 31 M60 14 L51 35 L57 43 L63 28 M50 35 L50 82 M33 60 L42 58 M58 58 L67 60"),
 "shoes": (
  "M17 46 Q21 49 30 50 L39 55 L49 36 L54 37 Q59 53 72 55 Q86 57 89 65 L87 73 Q60 81 17 71 Q13 60 17 46 Z",
  "M16 65 Q54 75 87 65 M49 44 L60 44 M46 49 L59 50 M43 55 L55 56 M20 53 L30 57"),
 "home": (
  "M23 25 Q46 16 70 25 Q67 48 64 51 Q61 58 53 60 L54 65 L64 68 L64 72 Q45 76 28 71 L28 68 L38 65 L39 60 Q27 56 23 25 Z M69 30 Q84 23 85 35 Q87 47 66 51 L67 45 Q78 42 79 36 Q79 31 68 36 Z",
  "M25 26 Q46 31 68 26 M28 41 Q45 46 65 42 M18 77 Q45 84 77 77"),
 "furniture":(
  "M25 26 Q49 21 73 27 L69 48 L62 50 L65 56 L78 58 L79 65 L72 67 L76 81 L71 82 L64 68 L37 68 L31 83 L25 82 L31 66 L24 65 L23 58 L34 55 L35 50 L28 49 Z",
  "M33 34 Q50 30 66 35 M36 53 Q50 48 62 52 M28 61 L72 61"),
 "book": (
  "M13 27 Q32 20 49 33 Q67 20 87 25 L85 69 Q66 67 51 79 Q32 68 16 72 Z",
  "M20 31 Q34 28 46 37 M21 39 Q33 37 43 43 M53 37 Q68 28 80 30 M53 45 Q67 37 77 38 M49 35 L50 74 M16 77 Q32 73 49 83 Q70 73 85 74"),
 "stationery":(
  "M26 59 L61 19 L73 30 L38 70 L23 76 Z M67 15 L72 11 L82 21 L77 27 Z",
  "M30 57 L40 65 M31 62 L28 69 M41 54 L65 27 M18 83 Q40 78 50 81 Q62 84 80 75"),
 "accessories":(
  "M16 38 L31 22 L69 22 L84 38 L50 79 Z",
  "M17 38 L83 38 M31 22 L38 37 L50 75 L62 37 L69 22 M38 37 L50 23 L62 37"),
 "beauty":(
  "M38 16 L61 16 L61 25 L57 27 L57 34 Q73 34 75 43 L76 75 Q73 82 51 82 Q28 82 25 75 L26 42 Q28 34 44 34 L44 27 L38 25 Z",
  "M40 22 L58 22 M34 39 Q50 35 66 39 M34 47 L66 47 L66 66 L34 66 Z M42 57 Q50 46 58 57 Q50 67 42 57"),
 "food":(
  "M25 47 Q32 33 44 35 Q54 25 69 33 Q83 33 85 47 Q88 63 68 72 L26 76 Q14 74 15 64 Q15 54 25 47 Z",
  "M32 44 Q45 43 45 55 M47 36 Q61 37 61 50 M64 34 Q76 35 76 45 M22 66 Q47 65 75 55"),
 "restaurant":(
  "M16 60 Q20 51 31 47 Q34 39 45 38 L46 32 Q44 29 49 25 Q56 22 56 30 L53 36 Q72 38 78 48 Q83 53 85 60 Z M12 65 Q48 61 89 65 L82 72 L19 72 Z",
  "M26 55 Q37 43 51 43 M20 68 L79 68"),
 "cafe":(
  "M18 36 Q43 29 64 36 L63 41 Q82 32 84 45 Q87 56 61 62 Q57 71 47 71 L30 69 Q21 61 18 36 Z",
  "M22 38 Q42 43 60 37 M65 46 Q75 40 78 45 Q78 50 63 55 M22 77 Q44 83 72 74 M37 28 Q31 23 39 17 M48 27 Q45 23 51 18"),
 "electronics":(
  "M49 16 Q73 16 77 43 L75 47 L79 49 L77 68 Q71 75 60 74 L59 55 Q61 49 68 46 L70 42 Q66 24 50 24 Q30 25 29 43 L32 47 Q40 48 42 55 L40 74 Q24 75 21 68 L22 49 L24 45 Q25 17 49 16 Z",
  "M29 54 L28 65 M69 54 L67 66 M50 78 Q60 79 71 75"),
 "mobile":(
  "M37 16 Q51 11 69 16 L64 81 L29 79 Z",
  "M39 24 L65 23 L60 66 L34 65 Z M43 72 L53 72"),
 "optics":(
  "M13 37 Q29 31 44 40 Q51 37 57 40 Q70 28 88 35 L86 43 L83 46 Q82 67 64 66 Q56 64 53 48 Q50 44 46 47 Q43 66 27 67 Q17 65 15 46 L12 43 Z",
  "M21 43 Q30 37 40 44 Q39 58 29 60 Q21 59 21 43 Z M60 44 Q70 37 79 41 Q77 57 67 59 Q61 58 60 44 Z"),
 "sports":(
  "M16 69 L40 29 L47 39 L58 18 L88 70 Z",
  "M23 63 L40 37 L43 49 L49 45 M45 57 L58 27 L68 47 L59 43 L54 50 M22 76 L79 76"),
 "toy":(
  "M24 34 Q13 22 24 16 Q34 12 39 26 Q50 20 61 26 Q70 11 80 20 Q86 29 74 36 Q83 48 75 61 Q69 72 51 74 Q34 73 27 65 Q15 52 24 34 Z",
  "M28 42 Q32 36 36 42 M62 42 Q67 36 71 42 M42 52 Q50 47 58 52 L50 58 Z M50 58 L50 61 Q46 66 41 61 M50 61 Q54 66 59 61"),
 "arcade":(
  "M21 55 Q24 49 41 48 L42 35 Q33 29 39 22 Q47 14 55 23 Q59 30 49 35 L49 47 L76 45 L85 57 L82 74 L16 77 Z",
  "M19 60 L80 56 M30 66 L44 65 M58 51 L63 50 M69 50 L75 49 M43 25 Q46 22 49 24"),
 "music":(
  "M32 55 L34 25 L73 15 L72 61 Q69 73 58 72 Q48 70 53 61 Q57 55 66 55 L67 32 L40 39 L38 67 Q35 78 24 76 Q15 73 19 64 Q24 56 32 55 Z",
  "M39 29 L67 22"),
 "cinema":(
  "M17 45 L79 39 L84 71 L23 77 Z M15 30 L76 17 L80 32 L19 44 Z",
  "M23 31 L32 38 M39 27 L48 35 M55 23 L65 31 M30 54 L71 50 M32 63 L55 61"),
 "garden":(
  "M25 52 Q50 48 75 52 L68 79 Q50 86 33 79 Z M46 48 Q21 47 19 21 Q41 20 49 43 Q52 16 80 15 Q78 43 55 48 Z",
  "M22 25 L46 46 M75 21 L54 43 M29 59 Q47 64 71 58"),
 "pharmacy":(
  "M31 62 L55 30 Q65 17 78 27 Q87 36 77 51 L57 76 Q46 86 34 78 Q26 71 31 62 Z",
  "M42 51 L63 63 M60 32 Q66 26 72 30 M31 48 Q20 44 16 28 Q32 28 36 39"),
 "service":(
  "M17 59 Q20 39 44 37 L48 30 L57 31 L58 37 Q80 43 84 60 L84 65 L16 65 Z M15 70 L86 70 L88 76 L13 76 Z",
  "M28 53 Q33 45 45 44 M46 25 L60 26"),
 "gallery":(
  "M17 25 L81 19 L85 72 L22 79 Z",
  "M23 31 L74 26 L78 64 L28 70 Z M30 62 L41 46 L51 54 L61 38 L75 57 M57 33 L57 34"),
}

TRADES = {
 "food":("juniper","saffron"), "cafe":("cocoa","jade"), "restaurant":("vermilion","cocoa"),
 "book":("navy","jade"),"apparel":("wine","navy"),"beauty":("clay","wine"),
 "home":("jade","cocoa"),"furniture":("cocoa","navy"),"garden":("juniper","jade"),
 "sports":("navy","vermilion"),"electronics":("navy","slate"),"mobile":("slate","jade"),
 "optics":("jade","navy"),"accessories":("wine","slate"),"cinema":("wine","navy"),
 "arcade":("slate","vermilion"),"music":("slate","wine"),"toy":("vermilion","jade"),
 "pharmacy":("juniper","slate"),"shoes":("cocoa","slate"),"service":("slate","jade"),
 "stationery":("clay","navy"),"gallery":("wine","cocoa"),
}
# Dark printing ink, light stock, complementary second ink.
INKS = {
 "juniper":("#24483e","#f1edcc","#dfb257"),"jade":("#204e50","#e5efdf","#d99c5f"),
 "navy":("#283c50","#efe9d7","#d8ac68"),"cocoa":("#57382e","#f2dfbc","#78a398"),
 "wine":("#573441","#f0dee0","#dca96e"),"vermilion":("#823f33","#f7e6cb","#dda660"),
 "slate":("#323f52","#e5e8dc","#82b4b3"),"clay":("#764938","#f5e6d3","#b8c9ae"),
 "saffron":("#705130","#f5ebce","#89ac86"),
}

class Linework(BasePen):
    def __init__(self):
        super().__init__(None)
        self.outlines=[]
        self.segment=[]
    def _moveTo(self,p):
        self._endPath()
        self.segment=[p]
    def _lineTo(self,p): self.segment.append(p)
    def _curveToOne(self,p1,p2,p3):
        p0=self.segment[-1]
        for i in range(1,15):
            t=i/14; s=1-t
            self.segment.append(tuple(s*s*s*a+3*s*s*t*b+3*s*t*t*c+t*t*t*d for a,b,c,d in zip(p0,p1,p2,p3)))
    def _qCurveToOne(self,p1,p2):
        p0=self.segment[-1]
        for i in range(1,11):
            t=i/10; s=1-t
            self.segment.append(tuple(s*s*a+2*s*t*b+t*t*c for a,b,c in zip(p0,p1,p2)))
    def _closePath(self):
        if self.segment: self.segment.append(self.segment[0])
        self._endPath()
    def _endPath(self):
        if self.segment:self.outlines.append(self.segment)
        self.segment=[]

@lru_cache(None)
def lines(d):
    pen=Linework()
    parse_path(d,pen)
    pen._endPath()
    return pen.outlines

@lru_cache(256)
def font(face,size):
    return ImageFont.truetype(str(FONT / (face+'.ttc')),max(6,int(size*S)),index=0)

def bounds(d,xy,txt,f,fill):
    d.text((xy[0]*S,xy[1]*S),txt,fill=fill,font=f,anchor="lm",stroke_width=0)

def rgb(hexcolour):
    return tuple(int(hexcolour[i:i+2],16) for i in (1,3,5))

def blend(a,b,t):
    return tuple(round(i*(1-t)+j*t) for i,j in zip(rgb(a),rgb(b)))

def print_sign(store, brand, geometry):
    seed=store['seed']; wing=store['wing']; trade=store['category']
    a,b,c=INKS[TRADES[trade][(seed//11)%2]]
    pale=(seed//7+(wing=="A"))%4 in [0,1]
    ink,paper=(a,b) if pale else (b,a)
    # A strip with a physical aspect of twelve-to-one is often allocated a
    # four-to-one UV rectangle. Print on a square-pixel virtual sheet sized
    # to the real fascia, then resample into that immutable UV envelope.
    width_m,height_m=geometry
    width=max(342,min(1920,round(128*width_m/height_m)))
    wide=width>780
    im=Image.new("RGB",(width*S,128*S),paper)
    d=ImageDraw.Draw(im)
    def box(xy,col):
        d.rectangle(tuple(int(v*S) for v in xy),fill=col)
    def path(points,col,width=1):
        d.line([(round(x*S),round(y*S)) for x,y in points],fill=col,width=round(width*S),joint="curve")
    right=seed%4==1
    family=seed//3%4
    mid=width-59 if right else 58
    if family==0:
        # Square enamel tablet with a clipped inner bezel.
        box((mid-50,9,mid+50,119),a if pale else b)
        edge=[(mid-39,33),(mid-25,18),(mid+39,18),(mid+39,96),(mid+25,111),(mid-39,111),(mid-39,33)]
        path(edge,c,1)
        symbol=(b,a) if pale else (a,b)
    elif family==1:
        # Stamped vermeil rim; the engraved stock is continuous with the fascia.
        d.ellipse(tuple(int(v*S) for v in (mid-46,18,mid+46,110)),outline=ink,width=2*S)
        d.arc(tuple(int(v*S) for v in (mid-42,22,mid+42,106)),start=37,end=215,fill=c,width=2*S)
        symbol=(ink,paper)
    elif family==2:
        # A broad flat-cut fin engraved into a darker or lighter contrasting end.
        tx=mid+(48 if not right else -48)
        d.polygon([(int(x*S),int(y*S)) for x,y in ([(0,0),(tx+19,0),(tx-7,128),(0,128)] if not right else [(width,0),(tx-18,0),(tx+7,128),(width,128)])],fill=a if pale else b)
        path([(tx+13,0),(tx-13,128)] if not right else [(tx-12,0),(tx+14,128)],c,2)
        symbol=(b,a) if pale else (a,b)
    else:
        # Silkscreen maker's device in a raised oblong cartouche.
        d.rounded_rectangle(tuple(int(v*S) for v in (mid-44,18,mid+44,110)),radius=34*S,fill=blend(a,b,.16 if not pale else .79))
        symbol=(ink,paper)
    # Original product cut, centrally registered to the envelope.
    for i,plate in enumerate(MARKS[trade]):
        for seg in lines(plate):
            coords=[((mid+(x-50)*.94)*S,(64+(y-50)*.94)*S) for x,y in seg]
            if i==0:d.polygon(coords, fill=symbol[0])
            else:d.line(coords,fill=symbol[1],width=2*S,joint='curve')
    x=22 if right else 125
    right_edge=width-(124 if right else 22)
    title=brand['name']
    category=brand['category']
    face=('NotoSerifCJK-Bold' if family in (0,3) else 'NotoSansCJK-Bold')
    # Thin narrow sign boxes keep the local-language descriptor beneath.
    # On a wide fascia the shop name, trade and emblem read horizontally.
    trade_font=font('NotoSansCJK-Regular',28 if wide else 15)
    description_width=trade_font.getlength(category)/S
    if wide and right_edge-x < description_width+430:
        trade_font=font('NotoSansCJK-Regular',21)
        description_width=trade_font.getlength(category)/S
    limit=right_edge-x-(description_width+72 if wide else 0)
    size=(71 if family in (0,3) else 67) if wide else 40
    while font(face,size).getlength(title)>limit*S and size>16:size-=1
    title_y=65 if wide else 54
    bounds(d,(x,title_y),title,font(face,size),ink)
    if wide:
        end=x+font(face,size).getlength(title)/S
        dleft=right_edge-description_width
        path([(end+22,67),(dleft-25,67)],c if not pale else blend(a,c,.45),2)
        bounds(d,(dleft,65),category,trade_font,ink)
    else:
        path([(x,84),(x+min(limit,54+seed%53),84)],c if not pale else blend(a,c,.57),2)
        bounds(d,(x,103),category,trade_font,ink)
    if family==0:path([(4,4),(width-4,4),(width-4,124),(4,124),(4,4)],blend(a,b,.48),1)
    elif family==1:box((0,122,width,128),c)
    return im.resize((512,128),Image.Resampling.LANCZOS)

def build():
    stores={s['id']:s for s in json.loads((ROOT/'source/v37/departments.json').read_text())}
    brands=json.loads((ROOT/'source/v17/brands.json').read_text())
    aspects=json.loads((Path(__file__).parent/"sign-aspects.json").read_text())
    pages={}
    used=set()
    for brand in brands:
        row=stores[brand['store_id']]
        page=brand['v17_atlas']
        if page not in pages: pages[page]=Image.new('RGB',(2048,2048),'#ded5c3')
        u,v,w,h=brand['v17_rect']
        assert (w,h)==(.25,.0625)
        marker=(page,u,v)
        assert marker not in used
        used.add(marker)
        geometry=aspects.get(row["id"],[min(5.4,brand["max_width_m"]*.90),.43])
        pages[page].paste(print_sign(row,brand,geometry), (round(u*2048),round(v*2048)))
    assert len(used)==len(stores)==480
    for name,sheet in pages.items():
        sheet.save(SIGNS/name,optimize=False,compress_level=6)
    print(f'{len(used)} tenant signs in {len(pages)} existing UV sheets; {len(MARKS)} original trade engravings')

if __name__=='__main__':build()
