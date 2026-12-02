"""Build fitted wall displays, actual stock and photographic campaign panels in metres."""
import json, math, struct, sys
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
ROOT=Path(__file__).resolve().parents[4]
sys.path.insert(0,str(ROOT/'authoring/v39retail'))
from merchandise import Goods, CATEGORIES, ASSORTMENT, PAL, DT, MATT, METAL, PRINT, LAMP, VENEER
from print_campaign import photo, font, rgb

OUT=ROOT/'assets/v40/density/retail'
PAPER='#f4edda'; BRONZE='#b79968'; OAK='#a78160'; STEEL='#bccbc6'; INK='#283338'
WIDTHS=[1.2,1.8,2.64]
DEPTHS=[.50,.62,.70]
DEPARTMENTS={
 'apparel':('rail','Fabric notes','Cut & drape'), 'shoes':('steps','On foot','Sole study'),
 'beauty':('studio','Colour story','Daily ritual'), 'pharmacy':('studio','Care index','Skin journal'), 'optics':('studio','Frame fitting','Lens studio'),
 'book':('library','New editions','The reading list'),'stationery':('library','On paper','Ink & line'),'music':('record','Listening bar','Side two'),
 'food':('market','From the market','In season'),'cafe':('counter','The brew bar','Roast notes'),'restaurant':('counter','At the table','Chefs selection'),
 'home':('salon','Objects at home','Everyday form'),'furniture':('salon','Material study','Living room'),'garden':('garden','Botanical file','In the garden'),
 'mobile':('tech','Hands on','Pocket lab'),'electronics':('tech','Sound & image','Listening test'),
 'sports':('field','Field tested','Base camp'),'arcade':('play','Player select','High score'),'toy':('play','The workshop','Play stories'),
 'service':('desk','Visitor desk','At your service'),'accessories':('jewel','Fine details','The collection'),
 'cinema':('film','Now showing','Screening room'),'gallery':('salon','Open studio','Gallery notes')
}
PAL4=[('#263c3a','#dbb077','#e9debd'),('#503e47','#d77765','#f5e3ce'),('#334552','#cc9d64','#dce6da'),('#5c493b','#849c80','#f1d7a3'),('#324139','#b58250','#eadfc8'),('#403b54','#a489b0','#e0d5c8')]
@lru_cache(None)
def product(cat,key,v):
    return Goods(cat,v).make_stock(key)

def atlas(dst):
    tw,th=242,320
    sheet=Image.new('RGB',(tw*8,th*6),PAPER)
    for i,cat in enumerate(CATEGORIES):
        for ed in range(2):
            j=i*2+ed
            dark,accent,cream=PAL4[(i*3+ed*2)%len(PAL4)]
            chip=Image.new('RGB',(tw,th),cream)
            d=ImageDraw.Draw(chip)
            d.rectangle((0,0,tw-1,43),fill=dark)
            d.text((12,12),CATEGORIES[cat][0].upper(),font=font('Sans-Bold',16),fill=cream)
            key=ASSORTMENT[cat][(i+ed*2)%len(ASSORTMENT[cat])]
            img=photo(product(cat,key,(i+ed)%3),196,(rgb(cream),rgb(dark)))
            chip.paste(img,((tw-196)//2,44))
            d.line((12,239,tw-12,239),fill=accent,width=3)
            title=DEPARTMENTS[cat][ed+1]
            size=25
            while d.textlength(title,font=font('Serif',size))>tw-23:size-=1
            d.text((11,244),title,font=font('Serif',size),fill=dark)
            d.text((13,292),'IN STORE  /  '+key.upper(),font=font('Sans-Bold',10),fill=dark)
            d.rectangle((tw-34,288,tw-12,308),fill=dark)
            d.text((tw-31,291),f'{ed+1:02}',fill=cream,font=font('Sans-Bold',10))
            sheet.paste(chip,(j%8*tw,j//8*th))
    sheet.save(dst)

class Display(Goods):
    def __init__(self,cat,edition,scale,junior=False):
        super().__init__(cat,edition)
        self.w=WIDTHS[scale];self.d=DEPTHS[scale];self.s=scale;self.ed=edition;self.junior=junior
        self.dark,self.accent,self.light=PAL4[(list(CATEGORIES).index(cat)*3+edition*2)%len(PAL4)]
        self.back=-self.d/2+.08
        self.items=[]

    def poster(self,x,y,z,w,h):
        tile=list(CATEGORIES).index(self.cat)*2+self.ed
        left=(tile%8+.008)/8;right=(tile%8+.992)/8;top=(tile//8+.008)/6;bot=(tile//8+.992)/6
        self.face([(x-w/2,y-h/2,z),(x+w/2,y-h/2,z),(x+w/2,y+h/2,z),(x-w/2,y+h/2,z)],'#ffffff',5,[(left,bot),(right,bot),(right,top),(left,top)])
    def deck(self,x,y,z,w,d,col=OAK,th=.043):
        self.roundbox(x,y-th*.5,z,w,th,d,.012,col,VENEER if col==OAK else MATT)
    def board(self,x,y,z,w,h,tone):
        self.roundbox(x,y,z,w,h,.055,.024,tone)
    def pole(self,x,y1,y2,z,r=.018,c=BRONZE):
        self.tube((x,y1,z),(x,y2,z),r,c)
    def place(self,key,x,base,z,limits,angle=0,top=False):
        src=product(self.cat,key,(self.ed+self.s)%3)
        tilt=math.radians(angle);co,si=math.cos(tilt),math.sin(tilt)
        r=np.array([[co,0,si],[0,1,0],[-si,0,co]],dtype='f')
        pts=np.concatenate([a['p']@r.T for a in src.values()])
        lo,hi=pts.min(0),pts.max(0);dims=hi-lo
        scale=min(min(np.array(limits)/np.maximum(dims,.001)),1.35)
        if self.junior and key in ("blouse","dress","jacket"):scale=min(.87,scale)
        center=np.array([(hi[0]+lo[0])*.5,hi[1] if top else lo[1],(hi[2]+lo[2])*.5])
        for mat,arr in src.items():
            buf=arr.copy();buf['p']=(buf['p']@r.T-center)*scale+[x,base,z];buf['n']=buf['n']@r.T
            self.data[mat].extend(buf.tobytes())
        self.items.append(key)
    def backdrop(self,left,right,height):
        # Detached fins: dedicated services panel, not a solid wall across the tenant.
        full=right-left;b=self.back
        self.board((left+right)*.5,height*.5,b,full,height,self.dark)
        for x in [left+.025,right-.025]:
            self.pole(x,.04,height-.03,b+.037,.010,BRONZE)
    def built(self):
        w,d,b,s=self.w,self.d,self.back,self.s
        left,right=-w/2+.065,w/2-.065;span=right-left
        style=DEPARTMENTS[self.cat][0]
        self.deck(0,.115,0,w-.045,d-.035,INK,.115)
        # One wing carries a legible editorial plate; merchandise occupies the other.
        side=-1 if self.ed==0 else 1
        poster_w=min(.54,span*.34)
        px=side*(span/2-poster_w/2)
        h=1.92 if style in ['counter','salon','library','desk'] else 2.12
        self.backdrop(px-poster_w/2,px+poster_w/2,h)
        self.poster(px,h-.43,b+.030,poster_w*.89,poster_w*1.22)
        x0=left+(poster_w+.055 if side<0 else 0)
        x1=right-(poster_w+.055 if side>0 else 0)
        rw=x1-x0;cx=(x1+x0)/2
        keys=ASSORTMENT[self.cat]; offset=self.ed*self.s+self.ed
        def stock(i):return keys[(i+offset)%len(keys)]
        fore=.042
        if style=='rail':
            bar_y=1.50 if self.junior else 1.84
            for x in (x0+.03,x1-.03):self.pole(x,.105,bar_y+.02,b+.104,.021,self.dark)
            self.tube((x0+.025,bar_y,b+.104),(x1-.025,bar_y,b+.104),.022,BRONZE)
            n=1 if s==0 else 2 if s==1 else 3
            for j in range(n):
                self.place(('blouse','dress','jacket')[(j+self.ed)%3],x0+rw*(j+.5)/n,bar_y+.009,b+.104,(rw/n*.92,1.06,.25),-8+j*6,True)
            self.deck(cx,.33,fore,rw*.89,d*.60)
            self.place('bag',cx,.33,fore,(rw*.65,.4,d*.49),-8)
        elif style in ['counter','market','garden']:
            self.roundbox(cx,.429,.002,rw,.63,d-.11,.033,OAK,VENEER)
            self.deck(cx,.775,.002,rw+.012,d-.076,PAPER,.065)
            self.deck(cx,1.24,b+.101,rw*.91,d*.37,OAK)
            self.pole(x0+.036,.75,1.81,b+.028,.017,self.dark)
            self.pole(x1-.036,.75,1.81,b+.028,.017,self.dark)
            # A striped canvas valance for fresh food; slender lit gantry in table-service stores.
            if style=='market':
                for j in range(7):
                    a=x0+j*rw/7;u=x0+(j+1)*rw/7
                    self.face([(a,1.83,b+.021),(u,1.83,b+.021),(u,1.71,d*.26),(a,1.71,d*.26)],self.accent if j%2 else PAPER)
                    self.face([(a,1.65,d*.26),(u,1.65,d*.26),(u,1.71,d*.26),(a,1.71,d*.26)],self.accent if j%2 else PAPER)
            else:
                self.deck(cx,1.84,b+.078,rw,.15,self.dark)
                self.box(cx,1.79,b+.10,rw*.84,.018,.04,PAPER,LAMP)
            n=1 if s==0 else 2 if s==1 else 3
            for j in range(n):self.place(stock(j),x0+rw*(j+.5)/n,.779,.042,(rw/n*.93,.43,d*.65),-6+7*j)
            self.place(stock(3),cx,1.241,b+.106,(rw*.68,.36,d*.31))
        elif style in ['library','record','tech','play','steps','field']:
            # Recessed product and book bays alternate vertical display and low try-out rail.
            self.backdrop(x0,x1,1.78 if style in ['steps','play'] else 1.97)
            self.deck(cx,.69,.025,rw,d*.76, self.dark if style in ['tech','play'] else OAK,.065)
            self.deck(cx,1.24,b+.123,rw*.92,d*.43,OAK,.038)
            self.box(cx,1.20,b+.195,rw*.84,.014,.015,PAPER,LAMP)
            if style in ['library','record']:
                self.box(cx,1.263,b+.123+d*.193,rw*.90,.046,.020,BRONZE,METAL)
                self.box(cx,.705,.025+d*.347,rw*.93,.030,.016,BRONZE,METAL)
            n=1 if s==0 else 2 if s==1 else 3
            for j in range(n):
                self.place(stock(j),x0+rw*(j+.5)/n,.692,.038,(rw/n*.95,.46,d*.65),-7+j*7)
            n_top=1 if s<2 else 2
            for j in range(n_top):
                self.place(stock(j+3),cx+rw*((j+.5)/n_top-.5)*.91,1.241,b+.114,(rw*.87/n_top,.43,d*.38),8-j*10)
            if style=='field':
                self.pole(x0+.045,.73,1.68,b+.065,.024,STEEL)
        elif style=='salon' and self.cat=='furniture':
            # Material library: full hanging textile samples, a working reading lamp,
            # and a finish board on a continuous cabinet instead of isolated plinths.
            self.board(cx,1.032,b,rw*.98,1.82,'#a88668')
            self.roundbox(cx,.381,.018,rw*.96,.49,d*.68,.035,OAK,VENEER)
            self.deck(cx,.647,.018,rw*.98,d*.71,'#d1c0a0')
            pole_z=b+.099
            for xx in [x0+.038,x1-.038]:self.pole(xx,.61,1.83,b+.057,.015,BRONZE)
            self.tube((x0+.03,1.80,pole_z),(x1-.03,1.80,pole_z),.015,BRONZE)
            for j,tone in enumerate(['#617e79','#c5a282','#b77a63','#787775']):
                xx=x0+rw*(.30+.12*j);ww=rw*.165;hi=1.74;lo=1.13+.043*j
                self.tube((xx,hi,pole_z),(xx,1.80,pole_z),.006,BRONZE)
                for fold in range(6):
                    a=xx-ww/2+ww*fold/6;e=a+ww/6
                    za=pole_z+.010+(.013 if fold%2 else 0)+.007*j;ze=pole_z+.010+(.013 if (fold+1)%2 else 0)+.007*j
                    self.face([(a,lo+(fold%2)*.012,za),(e,lo+((fold+1)%2)*.012,ze),(e,hi,ze),(a,hi,za)],tone)
            lx=x0+rw*.17;rad=min(rw*.14,d*.21)
            self.profile(lx,.65,.056,[(0,rad*.9),(.018,rad),(.03,rad*.9)],INK,sides=20)
            self.pole(lx,.68,1.07,.056,.010,BRONZE)
            self.profile(lx,1.03,.056,[(0,rad),(.012,rad),(.12,rad*.66),(.132,rad*.63)],'#e5d9bd',sides=22)
            self.place('swatches',x1-rw*.20,.648,.016,(rw*.32,.22,d*.54),-10)
        elif style in ['studio','jewel','desk']:
            # Curved island counter, raised tester decks, illuminated oval consultation mirror.
            self.roundbox(cx,.53,-.001,rw*.94,.82,d*.75,.095,self.dark)
            self.deck(cx,.967,.006,rw,d*.88,PAPER,.06)
            self.roundbox(cx,1.019,b+.12,rw*.70,.11,d*.32,.028,self.accent)
            self.backdrop(x0,x1,1.81)
            mirror_h=.30 if style!='desk' else .13
            mx=cx;my=1.61;rx=min(rw*.36,.31);rz=b+.037
            points=[(mx+rx*math.cos(k*math.tau/30),my+mirror_h*math.sin(k*math.tau/30),rz+.006) for k in range(30)]
            self.face(points, '#b8cfcb',METAL)
            for a,other in zip(points,points[1:]+points[:1]):self.tube(a,other,.010,BRONZE)
            n=2 if s==0 else 3 if s==1 else 4
            for j in range(n):
                self.place(stock(j),x0+rw*(j+.5)/n,.968,d*.22,(rw/n*.85,.33,d*.29),-5+j*4)
            self.place(stock(3),cx,1.076,b+.117,(rw*.50,.27,d*.28))
        else:
            # Gallery room sets and film ephemera are composed around staggered plinths.
            self.board(cx,1.08,b,rw*.78,1.80,self.light)
            n=2 if s<2 else 3
            for j in range(n):
                xx=x0+rw*(j+.5)/n; height=(.47,.91,.68)[j]
                rad=min(rw/n*.455,d*.36)
                self.profile(xx,.113,.024,[(0,rad*.86),(.035,rad),(height-.03,rad),(height,rad*.95)],self.accent if j%2==0 else self.dark,sides=20)
                self.place(stock(j),xx,.113+height,.024,(rad*1.90,.54,rad*1.90),j*7)
            self.box(cx,1.74,b+.076,rw*.62,.022,.065,PAPER,LAMP)
        if s>0:
            # Embedded low-level glazing/lighting strip across the toe kick.
            self.box(0,.082,d/2-.017,w*.85,.014,.009,self.light,LAMP)
        result=self.arrays()
        vs=np.concatenate([a['p'] for a in result.values()])
        assert vs[:,0].min()>=-w/2-.006 and vs[:,0].max()<=w/2+.006 and vs[:,2].min()>=-d/2-.006 and vs[:,2].max()<=d/2+.008 and vs[:,1].max()<2.29,(self.cat,w,vs.min(0),vs.max(0))
        return result

def build(tmp,approved,rows):
    out=Path(tmp);out.mkdir(exist_ok=True,parents=True)
    available={r['id']:r['sites'] for r in json.loads(Path(approved).read_text())['results']}
    stores=json.loads(Path(rows).read_text());models={};sites=[]
    sector={row['id']:row['sector'] for row in json.loads((ROOT/'source/v37/departments.json').read_text())}
    for r in stores:
        for i,p in enumerate(available.get(r['id'],[])):
            key=(r['category'],(r['seed']+i)%2,WIDTHS.index(p[3]));name='%s_%d_%d'%key
            if r['category']=='apparel' and 'キッズ' in sector[r['id']]:
                key+= (True,);name+='_junior'
            sites.append({'id':r['id'],'wing':r['wing'],'floor':r['floor'],'p':[p[0],p[8]+.008,p[1]],'yaw':p[2],'w':p[3],'d':p[4],'entry':r['entry'],'distance':p[5],'front_sight':p[6],'angle_score':p[7],'model':name,'category':r['category'],'brand':r['brand']})
            models[name]=key
    (out/'sites.json').write_text(json.dumps(sites,ensure_ascii=False))
    atlas(out/'collection.png')
    for name,key in sorted(models.items()):
        obj=Display(*key);arr=obj.built()
        with open(out/(name+'.bin'),'wb') as f:
            for mat in range(6):
                a=arr.get(mat)
                f.write(struct.pack('<I',0 if a is None else len(a)))
                if a is not None:f.write(a.tobytes())
    print(len(models),'unique display assemblies for',len(sites),'sites',flush=True)
if __name__=='__main__':build(*sys.argv[1:])
