"""Author the shared merchandise sets and photographic display treatments."""
from pathlib import Path
import sys, math, json
from PIL import Image, ImageDraw, ImageFont, ImageOps
from fit_departments import CATEGORIES, ROOT
sys.path.insert(0,str(ROOT/'authoring/v36/retail'))
from model import Case, MATT, METAL, PRINT, LAMP, cream, coal, oak, gold, paper, steel

OUT=ROOT/'assets/v37'
PHOTOS=[0,1,2,3,4,5,6,7,8,9,7,14,10,11,2,12,13,15,14,3,14,15,8]
CATS=list(CATEGORIES)
PALETTES=[('#344848','#ebdfc8','#a35c42','#a1afa2'),('#4c3947','#f6e2c2','#b66456','#bfab90'),('#284450','#e9dac3','#b79347','#728f9a'),
          ('#3e4837','#f0e1c1','#9e684b','#94a27e'),('#353849','#ece4d8','#987785','#b8b3aa')]
def typeface(size,serif=False):
    name='DejaVuSerif' if serif else 'DejaVuSansCondensed-Bold'
    return ImageFont.truetype('/usr/share/fonts/truetype/dejavu/'+name+'.ttf',size)

def make_prints(master):
    source=Image.open(master).convert('RGB'); w,h=source.size
    # Each page holds no more than 24 editorial lightboxes, with inset UVs and mip gutters.
    stores=json.loads((ROOT/'source/v37/departments.json').read_text())
    for pg in range((len(stores)+23)//24):
        atlas=Image.new('RGB',(2048,1536))
        for index,s in enumerate(stores[pg*24:pg*24+24]):
            i=CATS.index(s['category']); k=PHOTOS[i]; cx,cy=k%4,k//4
            image=source.crop((round(cx*w/4)+3,round(cy*h/4)+3,round((cx+1)*w/4)-3,round((cy+1)*h/4)-3))
            dark,light,accent,_=PALETTES[(i+s['concept'])%5]
            tile=Image.new('RGB',(512,256),dark); d=ImageDraw.Draw(tile)
            wide=s['concept']%2==0
            image=ImageOps.fit(image,(286 if wide else 219,256))
            tile.paste(image,(0 if wide else 293,0))
            left=299 if wide else 19; width=202 if wide else 258
            headline=s['brand'].split(); d.text((left,19),s['wing']+" / "+s['floor']+"    "+s['id'],font=typeface(13),fill=light)
            for n,word in enumerate(headline[:3]):
                sz=min(37,int(34*width/max(1,typeface(34,True).getlength(word))))
                d.text((left,57+n*38),word,font=typeface(sz,True),fill=light)
            d.line((left,198,left+width-13,198),fill=accent,width=3)
            d.text((left,210),CATEGORIES[s['category']][1+s['seed']%3],font=typeface(19),fill=light)
            atlas.paste(tile,((index%4)*512,(index//4)*256))
        atlas.save(OUT/f'edition-{pg:02}.webp',quality=87,method=4)
    # Smooth broad weave / tile detail visible across the sales floor, shared across shops.
    import numpy as np
    rng=np.random.default_rng(37)
    yy,xx=np.indices((512,512));grain=rng.normal(0,3,(512,512))
    for key in range(4):
        if key==0: pattern=7*np.sin(2*np.pi*(xx+yy)/64)+4*np.cos(2*np.pi*yy/7)
        elif key==1: pattern=9*((xx//64+yy//64)%2)+8*((xx%64<2)|(yy%64<2))
        elif key==2:pattern=9*np.sin(2*np.pi*(yy+8*np.sin(xx*2*np.pi/256))/32)
        else:pattern=8*np.cos(2*np.pi*np.hypot(xx%128-64,yy%128-64)/48)
        c=np.uint8(np.clip(212+pattern+grain,0,255))
        Image.fromarray(c).convert('RGB').save(OUT/f'fabric-{key}.webp',quality=86)

class Salon(Case):
    def __init__(self,cat,v):
        super().__init__(cat,'salon',v)
    def card(self,x,y,z,w,h,edition=None):
        # Unit UVs are bound to each shop's own page by per-instance custom data.
        self.face([(x-w/2,y-h/2,z),(x+w/2,y-h/2,z),(x+w/2,y+h/2,z),(x-w/2,y+h/2,z)],
                  '#ffffff',PRINT,[(0,1),(1,1),(1,0),(0,0)])
    def make(self):
        cat=self.cat; v=self.v; self.pal=PALETTES[(CATS.index(cat)+v)%len(PALETTES)]
        dark,light,accent,sage=self.pal; layout=CATEGORIES[cat][0]
        # 3.2 x 1.10 m shop-in-shop millwork. All parts stand on the same solid plinth.
        hero=(-1 if v%2==0 else 1)*.97
        hw=(1.06,1.13,.95)[v]; hh=(2.19,1.98,2.42)[v]
        # Different typologies: the bakery has an awning, the reading room
        # a library endcap, the cafe a timber screen and the atelier a rail.
        plinth=layout not in ('coffee','dining','living')
        if plinth:
            self.box(0,.072,0,3.16,.144,1.08,dark)
            self.box(0,.153,0,3.19,.035,1.10,oak if v==1 else light)
        if layout=='market':
            for x in [-1.47,1.47]:
                for z in [-.44,.43]:
                    self.tube((x,.17,z),(x,2.18 if z<0 else 1.98,z),.034,oak)
            for j in range(14):
                x0=-1.59+j*.227;x1=x0+.228
                col=[light,sage if v%2 else accent][j%2]
                self.face([(x0,1.98,.50),(x1,1.98,.50),(x1,2.22,-.48),(x0,2.22,-.48)],col)
                self.box((x0+x1)/2,1.922,.489,.228,.116,.022,col)
            self.box(hero,1.21,-.31,1.03,1.47,.12,oak)
            self.card(hero,1.49,-.239,.94,.50)
            self.box(hero,.83,.01,1.03,.12,.81,oak)
            for j in range(3):self.object(hero+(j-1)*.28,.89,.07,1.22,1+j+v)
        elif layout in ('coffee','dining','living'):
            # Full-height attended booth end returned into the seating back.
            for j in range(12):
                x=hero+(j-5.5)*.087
                h=1.16+.68*(.5+.5*math.cos(j*.39+v))
                self.box(x,h/2,-.45,.056,h,.09,oak)
            self.box(hero,1.06,-.37,1.06,.63,.052,dark)
            self.card(hero,1.06,-.335,.97,.54)
            self.box(hero,.38,-.04,1.02,.76,.83,oak)
            self.box(hero,.77,-.04,1.06,.035,.85,light)
            for j in [-1,1]:self.object(hero+j*.26,.79,.03,.94,abs(j+v))
        elif layout in ('library','paper','records'):
            self.box(hero,1.02,-.40,hw,1.71,.11,oak)
            self.card(hero,1.46,-.336,hw-.08,.54)
            for i in range(2):
                y=.42+i*.44;self.box(hero,y,-.06,hw+.04,.046,.55,light)
                for j in range(4):
                    x=hero+(j-1.5)*.22
                    self.object(x,y+.023,-.06,.74,i+j+v)
        elif layout in ('wardrobe','outfit'):
            for x in [-1.49,1.49]:
                self.box(x,1.22,-.37,.06,2.12,.07,dark)
            self.box(0,2.26,-.37,3.02,.07,.08,dark)
            for x in [hero-.39,hero+.39]:self.tube((x,2.25,-.37),(x,1.91,-.37),.009,gold)
            self.box(hero,1.56,-.36,1.01,.77,.06,dark)
            self.card(hero,1.56,-.322,.98,.73)
            self.box(hero,.45,.03,1.02,.58,.72,oak)
            self.box(hero,.755,.03,1.07,.042,.76,light)
            for j in range(3):
                for k in range(3-j%2):self.box(hero+(j-1)*.30,.80+k*.055,.02,.27,.048,.32,[sage,accent,light][j])
        elif layout=='arcade':
            self.box(hero,.68,-.04,.85,1.02,.78,dark)
            self.box(hero,1.56,-.13,.87,.79,.59,accent)
            self.card(hero,1.54,.173,.76,.55)
            for x in [hero-.44,hero+.44]:self.box(x,1.52,.16,.025,.77,.03,sage,LAMP)
            self.box(hero,1.08,.24,.91,.12,.49,coal)
            for j in range(5):self.profile(hero-.26+.13*j,1.14,.27,[(0,.041),(.018,.044)],light if j%2 else accent)
        else:
            # A stepped end composition with a photograph and lower service shelf.
            self.box(hero,(hh+.17)/2,-.42,hw,hh-.17,.165,dark)
            self.box(hero,1.34,-.32,hw-.075,1.07,.05,gold,METAL)
            self.card(hero,1.34,-.287,hw-.104,1.025)
            for dx in [-.36,-.23,.23,.36]:self.box(hero+dx,.448,-.32,.026,.5,.033,accent)
            self.box(hero,hh-.025,-.39,hw+.038,.048,.23,gold,METAL)
            self.box(hero,hh-.052,-.27,hw*.88,.024,.025,cream,LAMP)
        side=1 if hero<0 else -1
        at=lambda x: side*x
        if layout in ('wardrobe','outfit'):
            for x in [-.32,1.38]:self.tube((at(x),.18,-.18),(at(x),1.86,-.18),.024,steel)
            self.tube((at(-.32),1.86,-.18),(at(1.38),1.86,-.18),.021,gold)
            for j in range(4+v):
                x=at(-.20+j*1.44/(3+v)); length=(.56,.76,.92)[j%3]
                self.tube((x,1.86,-.18),(x,1.72,-.16),.009,gold)
                pts=[(-.11,1.67),(-.25,1.55),(-.30,1.28 if j%2 else 1.49),(-.19,1.27 if j%2 else 1.45),(-.16,1.50),(-.18,1.68-length),(.17,1.65-length),(.15,1.47),(.20,1.28 if j%2 else 1.45),(.30,1.30 if j%2 else 1.49),(.24,1.55),(.095,1.68),(0,1.64)]
                self.silhouette([(x+dx*.79,y) for dx,y in pts],(-.11+j*.016,.064),[accent,light,sage,dark][j%4])
            self.box(at(.51),.46,.235,1.47,.11,.49,oak)
            for j in range(3):
                for n in range(2+j%2):self.box(at(.02+j*.47),.545+n*.055,.24,.38,.048,.31,[sage,accent,light][j])
        elif layout in ('coffee','dining','living'):
            # Wraparound booth with channelled upholstery and pedestal tables.
            self.box(at(.55),.245,-.10,1.88,.49,.62,dark)
            self.box(at(.55),.55,-.10,1.92,.13,.65,sage)
            self.box(at(.55),.79,-.38,1.92,.52,.16,sage)
            for j in range(11): self.box(at(-.30+j*.17),.79,-.292,.010,.45,.012,light)
            for j in range(2):
                x=at(.04+j*.96)
                self.profile(x,0,.23,[(0,.18),(.032,.19),(.05,.047),(.82,.036)],gold,(1,.78),12,METAL)
                self.profile(x,.82,.22,[(0,.324),(.034,.33)],light,(1,.83),18)
                self.object(x,.854,.22,.82,j+v)
            if layout=='coffee':self.box(hero,.74,-.06,1.0,.06,.47,oak); self.object(hero,.77,-.05,.96,v)
        elif layout in ('library','paper','records','gallery','cinema'):
            self.box(at(.55),1.10,-.39,1.99,1.86,.12,oak)
            for level in range(3):
                y=.38+level*.49; self.box(at(.55),y,-.09,1.95,.047,.57,light)
                for j in range(5):
                    x=at(-.20+j*.36); high=(.22,.31,.26,.34)[(j+v)%4]
                    if layout in ('library','paper'):
                        for b in range(3):
                            self.box(x+(b-1)*.066,y+.028+high*.5,.05,.06,high,.20,[light,accent,sage,dark][(j+b+level)%4])
                            self.box(x+(b-1)*.066,y+high*.69,.152,.044,.014,.006,gold)
                    elif layout=='records':
                        self.box(x,y+.18,-.07,.30,.30,.037,[sage,accent,light][j%3])
                        self.profile(x,y+.033,.13,[(0,.125),(.012,.125)],coal,(1,.65),14)
                    else:self.object(x,y+.025,-.055,.80,j+v)
        elif layout=='arcade':
            for j in range(2):
                x=at(.10+j*.85)
                self.box(x,.65,-.05,.69,.96,.70,[dark,accent][j])
                self.box(x,1.43,-.22,.67,.87,.28,dark)
                self.box(x,1.48,-.067,.57,.49,.018,coal)
                for strip in range(5):
                    self.box(x+(strip-2)*.088,1.39+.06*math.sin(strip+v),-.054,.056,.16+.11*math.cos(j+strip),.009,[sage,accent,light][strip%3],LAMP)
                self.box(x,1.14,.12,.71,.09,.43,sage)
                self.profile(x-.14,1.185,.17,[(0,.015),(.10,.02),(.12,.037),(.16,.02)],gold)
                for b in range(3):self.profile(x+b*.07,1.19,.19,[(0,.024),(.017,.023)],light)
        elif layout=='market':
            for j in range(3):
                x=at(-.11+j*.62); y=.68+(.12 if j==1 else 0)
                self.box(x,(y+.17)/2,-.01,.60,y-.17,.84,oak)
                for n in [-.34,.34]:self.box(x,y+.074,n,.59,.13,.034,light)
                for b in range(3):
                    self.object(x,y+.017,(b-1)*.205,.90,(j+v)%3)
        else:
            # Horizontal display heights follow the merchandise type, not the storefront grid.
            levels={'tester':[.89,1.30], 'steps':[.46,.91,1.39], 'devices':[.91], 'desk':[.94],
                    'garden':[.40,.93], 'homeware':[.55,1.09], 'jewels':[.98], 'play':[.53,1.03]}[layout]
            for dx in [-.36,1.44]:self.box(at(dx),(.17+levels[-1])/2,-.12,.068,levels[-1]-.17,.58,dark)
            for i,y in enumerate(levels):
                self.box(at(.54),y,-.015,1.87,.065,.77,light if v%2 else oak)
                for j in range(3):
                    x=at(-.08+j*.60); self.object(x,y+.033,-.05+.07*(j%2),1.18 if layout not in ('garden','steps') else 1.35,j+i+v)
            if layout in ('devices','desk','tester','jewels'):
                self.box(at(.55),.54,-.05,1.81,.64,.64,dark)
                for j in range(3):self.box(at(j*.57),.58,.278,.48,.37,.016,accent if j==v else sage)
if __name__=='__main__':
    make_prints(sys.argv[1])
    raw=Path(sys.argv[2]);raw.mkdir(exist_ok=True,parents=True)
    for cat in CATS:
        for v in range(3):Salon(cat,v).save(raw/f'{cat}-{v}.bin')
