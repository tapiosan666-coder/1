"""Fabricate metre-scale shop departments with distinct service and merchandising equipment."""
from pathlib import Path
from functools import lru_cache
import sys, struct, math
import numpy as np
from tickets import uv as ticket_uv
ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT/'authoring/v39retail'))
from merchandise import Goods, ASSORTMENT, MATT, METAL, PRINT, LAMP, VENEER

CREAM='#e8ddc8'; WOOD='#976e51'; DARK='#293638'; STEEL='#a8b7b6'
LIGHT='#fff1c5'; AMBER='#d28a4a'; STONE='#c6bbab'
PAL = [('#325e59','#a88062','#e7d9ba'),('#415568','#ba8266','#e7d9bf'),('#564b55','#7e8d74','#eae0cd')]

@lru_cache(None)
def stock(cat,v,key):
    return Goods(cat,v).make_stock(key)

class Department(Goods):
    def __init__(self,category,edition,wall=False):
        super().__init__(category,edition)
        self.coat,self.trim,self.linen=PAL[edition]
        self.placed=[]
        if wall:self.wall()
        else:self.island()
    def product(self,k,x,y,z,size=1.,yaw=0.,edition=None):
        v=self.v if edition is None else edition%3
        self.placed.append((x,y,z,k))
        a,b=math.cos(yaw),math.sin(yaw)
        rot=np.array([[a,0,-b],[0,1,0],[b,0,a]])
        for material,data in stock(self.cat,v,k).items():
            d=data.copy()
            d['p']=d['p']@rot*size+np.array([x,y,z])
            d['n']=d['n']@rot
            self.data[material].extend(d.tobytes())
    def top(self,x,y,z,w,d,t=.055,col=WOOD):
        self.roundbox(x,y-t/2,z,w,t,d,.013,col)
    def leg(self,x,z,h):
        self.box(x,h*.5,z,.048,h,.048,STEEL,METAL)
    def table(self,x,y,z,w,d,col=WOOD):
        for sx in (-1,1):
            for sz in (-1,1):self.leg(x+sx*(w/2-.10),z+sz*(d/2-.075),y-.035)
        self.top(x,y,z,w,d,.052,col)
    def price(self,x,y,z,k=0,sku=None):
        # Ticket loader/moulding and a printed card only 105 x 67 mm.
        self.box(x,y,z,.113,.074,.013,DARK)
        if self.placed or sku:
            closest=min(self.placed,key=lambda q:(q[0]-x)**2+1.7*(q[1]-y)**2+(q[2]-z)**2) if not sku else (x,y,z,sku)
            w,h=.105,.066
            self.face([(x-w/2,y-h/2,z+.0076),(x+w/2,y-h/2,z+.0076),(x+w/2,y+h/2,z+.0076),(x-w/2,y+h/2,z+.0076)],'#ffffff',5,ticket_uv(closest[3]))
    def plinth(self,h=.44):
        self.roundbox(0,.049,0,2.35,.098,.84,.035,DARK)
        self.roundbox(0,(h+.083)/2,0,2.57,h-.083,.984,.025,self.coat)
        self.top(0,h+.038,0,2.60,1.005,.038)
        # Front only. Slats partly return around each end and ground the cabinet.
        for i in range(12):self.box(-1.14+i*.205,(h+.13)/2,.497,.022,h-.15,.010,self.trim)
        return h+.038
    def tray(self,x,y,z,w,d):
        self.top(x,y+.011,z,w,d,.024,self.trim)
        for a in [-1,1]:
            self.box(x+a*(w/2-.014),y+.033,z,.026,.05,d,self.trim)
            self.box(x,y+.032,z+a*(d/2-.01),w,.050,.020,self.trim)
    def market(self):
        h=self.plinth([.51,.65,.56][self.v])
        if self.v==0:
            # Two-tier greengrocer stand with three divided bins, a back rail and little paper tickets.
            for idx,x in enumerate([-.85,0,.85]):
                for j in range(2):
                    z=.235-j*.47;lev=h+j*.13
                    if j:self.box(x,h+.067,z,.78,.13,.44,WOOD)
                    self.tray(x,lev,z,.81,.43)
                    # Fruit fills the actual bin, including a staggered second course.
                    # Cauliflowers have a leaf collar; peppers a lobed profile; apples an inset calyx.
                    import random
                    rnd=random.Random(935+idx*35+j*11)
                    choices=['citrus','apple','peppers','cauliflower','aubergine','lemon']
                    variety=choices[idx+j*3]
                    batch=[(col,row,0) for row in range(3) for col in range(5)] + [(col+.45,row+.5,1) for col in range(1,4) for row in range(2)]
                    for col,row,tier in batch:
                        px=x+(col-2)*.138+rnd.uniform(-.014,.014)
                        pz=z+(row-1)*.115+rnd.uniform(-.011,.011)
                        rad=rnd.uniform(.049,.061)
                        py=lev+.021+tier*rad*1.43
                        if variety=='cauliflower':
                            for a in range(5):
                                phi=a*math.tau/5
                                self.leaf(px,py+.017,pz,math.sin(phi)*rad*.86,rad*.7,math.cos(phi)*rad*.86,rad*.42,'#738646')
                            self.ellipsoid(px,py+rad*.73,pz,rad*.93,rad*.69,rad*.84,'#ece7bd',9)
                            for a in range(5):
                                phi=a*math.tau/5
                                self.ellipsoid(px+math.sin(phi)*rad*.42,py+rad*1.03,pz+math.cos(phi)*rad*.38,rad*.43,rad*.37,rad*.36,'#f1e5b4',7)
                        elif variety=='peppers':
                            for a in range(4):
                                phi=a*math.tau/4
                                self.ellipsoid(px+math.sin(phi)*rad*.33,py+rad*.73,pz+math.cos(phi)*rad*.33,rad*.52,rad*.73,rad*.53,['#ac3629','#aa502d','#55804c'][int(col)%3],8)
                            self.tube((px,py+rad*1.32,pz),(px+.011,py+rad*1.60,pz+.007),.006,'#53613a',MATT)
                        elif variety=='aubergine':
                            self.ellipsoid(px,py+rad*.63,pz,rad*1.15,rad*.57,rad*.59,'#57435b',11)
                            self.leaf(px-rad*.82,py+rad*.74,pz,-rad*.40,rad*.25,0.,rad*.31,'#6c704b')
                        else:
                            tall=.79 if variety=='citrus' else .88 if variety=='apple' else .70
                            c={'citrus':['#e39728','#df882a','#f1a33a'],'apple':['#ba4837','#bf5a38','#a53d32'],'lemon':['#dbc043','#d6b644','#e6cf51']}[variety][rnd.randrange(3)]
                            self.ellipsoid(px,py+rad*tall,pz,rad*(1.1 if variety=='lemon' else 1.),rad*tall,rad*.91,c,11)
                            if variety=='apple':
                                self.tube((px,py+1.66*rad,pz),(px+.005,py+1.86*rad,pz+.002),.003,'#5d4633',MATT)
                            elif variety=='citrus' and int(col)%2==0:
                                self.leaf(px,py+rad*1.52,pz,rad*.28,rad*.07,rad*.19,rad*.08,'#718348')
                    self.price(x+.12,lev+.040,z+.22,idx,sku=variety)
        elif self.v==1:
            # Open deli chiller, insulated return walls, lighting lip and recirculation grille.
            for x in [-1.23,1.23]:self.box(x,h+.26,-.12,.052,.52,.71,self.coat)
            self.box(0,h+.30,-.43,2.46,.60,.06,STEEL,METAL)
            self.top(0,h+.61,-.25,2.52,.41,.045,self.coat)
            self.box(0,h+.557,-.10,2.34,.025,.020,LIGHT,LAMP)
            for i in range(16):self.box(-1.14+i*.152,.20,.501,.082,.035,.012,DARK)
            for i in range(7):
                x=(i-3)*.348
                for j in [0,1]:
                    z=.27-j*.42
                    self.product(['bento','sushi','fish'][(i//2+j)%3],x,h+.008,z,.79, 0,i//2)
                self.price(x,h+.043,.496,i)
        else:
            for i in range(3):
                x=(i-1)*.84
                for j in range(2):
                    y=h+j*.22;z=.20-.44*j
                    if j:self.box(x,y-.12,z,.76,.24,.39,self.trim)
                    self.tray(x,y,z,.80,.43)
                    self.product(['baguettes','croissants','sandwich'][i],x,y+.027,z,1.04,0,i)
                self.price(x,h+.04,.468,i)
    def couture(self):
        # Rail and hanging garments at one end, folded knitwear on nested hardwood islands at the other.
        self.top(0,.10,0,2.57,.99,.10,self.coat)
        for x in [-1.17,.04]:
            self.tube((x,.10,-.19),(x,1.62,-.19),.022,STEEL)
            self.tube((x,.105,-.43),(x,.105,.14),.030,self.coat)
        self.tube((-1.2,1.63,-.19),(.07,1.63,-.19),.023,STEEL)
        for i in range(4):
            k=['blouse','dress','jacket'][(i+self.v)%3]
            H={'blouse':.56,'dress':.70,'jacket':.63}[k]
            self.product(k,-1.04+i*.317,1.63-(H+.071),-.19,.97,.72,i+self.v)
        self.table(.69,.64,.03,1.03,.82,self.linen)
        self.product('scarf',.50,.64,.10,1.0);self.product('bag',.96,.64,-.03)
        self.price(.62,.603,.445)
    def library(self):
        self.plinth(.30)
        for i in range(3):
            h=.39+i*.26;z=.30-i*.32
            self.box(0,(h+.30)/2,z,2.49,h-.30,.30,self.trim)
            self.top(0,h,z,2.52,.33,.032,self.linen)
            self.box(0,h+.025,z+.15,2.51,.047,.021,STEEL,METAL)
            for j in range(5):
                key=[['folio','openbook','paperbacks'],['hardbacks','folio','records'],['folio','notebooks','hardbacks']][(self.v+i)%3][j%3]
                self.product(key,(j-2)*.47,h+.008,z,.94,0,j+self.v)
                if j%2==0:self.price((j-2)*.47+.12,h+.018,z+.166,j)
    def cosmetics(self):
        h=self.plinth(.73)
        self.roundbox(0,h+.052,-.18,2.36,.104,.54,.04,self.linen)
        for i in [-1,0,1]:
            x=i*.78
            # Oval lighted tester mirrors with a cast pedestal and double polished rim.
            self.tube((x,h+.06,-.28),(x,h+.64,-.28),.024,STEEL)
            self.ellipsoid(x,h+.53,-.27,.24,.31,.032,self.trim,20)
            self.ellipsoid(x,h+.53,-.233,.219,.281,.014,'#a1b4b9',20)
            self.ring(x,h+.53,-.216,.208,.270,0,.005,LIGHT,n=22,mat=LAMP)
            for j in range(2):self.product(['compact','perfume','lipstick','brushes'][(i+j+self.v)%4],x+(j-.5)*.30,h+.006,.242,.92,0,i+j)
            self.price(x+.19,h+.035,.49,i)
    def appliance(self):
        self.top(0,.11,0,2.58,.995,.11,self.coat)
        if self.v==0:
            # A full-height refrigerator with separately detailed upper/lower compartments.
            self.roundbox(-.88,1.0,-.045,.70,1.78,.79,.044,'#b7c1c1',METAL)
            for y,h in ((.44,.60),(1.32,1.09)):
                self.roundbox(-.88,y,.359,.681,h,.048,.017,'#d6d8ce')
                self.box(-.635,y,.394,.017,h*.51,.031,DARK)
        elif self.v==1:
            self.roundbox(-.82,.60,-.025,.83,.98,.76,.037,CREAM)
            for r,z,c in [(.298,.381,DARK),(.258,.400,STEEL),(.218,.410,'#546b71')]:self.wheel(-.82,.59,z,r,.025,c)
            self.wheel(-.64,.995,.372,.065,.025,STEEL)
            self.box(-1.02,1.012,.374,.20,.056,.016,DARK)
        else:
            self.box(-.75,.27,0,.68,.32,.55,WOOD);self.tube((-.75,.4,0),(-.75,.95,0),.035,STEEL)
            self.roundbox(-.75,1.04,-.08,1.00,.59,.038,.013,DARK)
            self.panel(-.75,1.04,-.056,.945,.53)
        self.table(.56,.79,.03,1.3,.83, self.linen)
        for i,k in enumerate(['laptop','headphones','speaker']):self.product(k,.15+i*.40,.79,.025,1.,0,i)
        self.price(.72,.765,.455)
    def tasting(self):
        h=self.plinth(.84)
        # The back bar makes a silhouette distinct from the low counter facing the visitor.
        self.top(-.58,h+.055,-.07,1.31,.68,.065, self.linen)
        for i,k in enumerate((['espresso','grinder','cups'] if self.cat=='cafe' else ['pot','ramen','sushi'])):self.product(k,-1.02+i*.43,h+.058,-.09,.88,0,i)
        for a in [-1,1]:
            self.tube((.64+a*.52,h+.02,-.37),(.64+a*.52,h+.48,-.37),.017,STEEL)
            self.tube((.64+a*.52,h+.48,-.37),(.64+a*.52,h+.48,.24),.012,STEEL)
        self.top(.64,h+.50,-.05,1.10,.67,.035,self.coat)
        self.box(.64,h+.466,.18,.99,.012,.016,LIGHT,LAMP)
        for i in range(3):
            x=.29+i*.34
            self.tray(x,h+.008,.12,.30,.35);self.product(['cake','croissants','sandwich'][i] if self.cat=='cafe' else ['ramen','bento','curry'][i],x,h+.034,.12,.78,0,i)
            self.price(x,h+.04,.495,i)
    def arcade(self):
        h=self.plinth(.48)
        # Claw crane gantry, prize deck, front controls and exchange machine.
        for x in [-1.16,.28]:
            for z in [-.37,.30]:self.box(x,h+.56,z,.045,1.12,.045,STEEL,METAL)
        self.top(-.44,h+1.17,-.035,1.53,.80,.10,self.trim)
        self.box(-.44,h+1.02,-.025,1.40,.042,.035,STEEL,METAL)
        self.tube((-.64,h+1.02,-.025),(-.64,h+.78,-.025),.012,STEEL)
        for i in [-1,1]:self.path([(-.64,h+.78,-.025),(-.64+i*.057,h+.7,-.025),(-.64+i*.068,h+.66,-.025),(-.64+i*.036,h+.64,-.025)],.008,STEEL,METAL)
        for i in range(3):self.product(['robot','hoops','train'][i],-1.01+i*.44,h+.01,.01,.82,0,i)
        self.top(-.44,h+.19,.38,1.53,.20,.055,self.linen)
        self.product('joystick',-.78,h+.19,.37,.70)
        self.roundbox(.84,.97,-.045,.57,.91,.70,.030,self.coat)
        self.panel(.84,1.13,.311,.47,.38);self.wheel(.79,.78,.323,.082,.028,STEEL)
    def fit_shoes(self):
        h=self.plinth(.50)
        for i,x in enumerate([-.90,-.27,.35,.91]):
            level=[.16,.32,.20,.39][(i+self.v)%4]
            self.tube((x,h,-.12),(x,h+level,-.12),.031,STEEL)
            self.top(x,h+level,-.10,.49,.43,.040,self.linen)
            self.product(['trainer','boot','sandal','trainer'][(i+self.v)%4],x,h+level,-.105,.95, .10*(i-1),i)
            self.price(x,h+.045,.486,i)
        # Rear quarter mirror to inspect pair fitting.
        self.box(-.98,h+.39,-.455,.43,.76,.035,self.trim)
        self.box(-.98,h+.39,-.433,.39,.71,.015,'#a3b9bc',METAL)
    def listening(self):
        h=self.plinth(.64)
        self.top(-.64,h+.06,-.035,1.10,.76,.056,self.linen)
        self.product('turntable',-.73,h+.06,-.01,1.22)
        self.product('headphones',-.23,h+.06,-.09,1.)
        for i in range(4):
            x=.07+i*.304
            self.tray(x,h+.028,-.02,.288,.70)
            self.product('records',x,h+.058,-.12,1.12,0,i)
            self.product('records',x+.016,h+.058,.14,.93,0,i+1)
        self.price(-.44,h+.045,.485)
    def sample_bar(self):
        h=self.plinth(.67)
        if self.cat=='optics':
            self.ellipsoid(0,h+.41,-.32,.20,.25,.025,STEEL,20)
            self.tube((0,h,-.32),(0,h+.41,-.32),.018,STEEL)
        for i in range(4):
            x=(i-1.5)*.58
            self.tray(x,h+.012,.03,.51,.60)
            if self.cat=='optics':
                self.product('glasses',x,h+.038,.06,.88,0,i)
            elif self.cat=='accessories':
                self.product(['watch','necklace','bangles'][i%3],x,h+.038,.06,1.,0,i)
            elif self.cat=='mobile':
                self.product(['phone','tablet','headphones','phone'][i],x,h+.038,.03,1.,.06*i,i)
                self.path([(x,h+.04,-.03),(x+.065,h+.042,-.12),(x+.116,h+.042,-.18),(x+.12,h+.042,-.25)],.004,STEEL,METAL)
            else:
                for j in range(2):self.product(['cream','balm','care','brushes'][(i//2+j+self.v)%4],x+(j-.5)*.22,h+.038,.035,.91,0,i)
            self.price(x,h+.055,.482,i)
    def media(self):
        h=self.plinth(.49)
        for i,x in enumerate([-.87,0,.87]):
            # Three wall-facing scenic easels with front display slots.
            self.tube((x-.18,h+.012,-.21),(x,h+.97,-.22),.016,STEEL)
            self.tube((x+.18,h+.012,-.21),(x,h+.97,-.22),.016,STEEL)
            self.box(x,h+.58,-.23,.57,.69,.03,self.trim)
            self.panel(x,h+.58,-.207,.51,.62,i)
            key=ASSORTMENT[self.cat][(self.v+i)%len(ASSORTMENT[self.cat])]
            self.product(key,x,h+.013,.165,.86,0,i)
            self.price(x,h+.05,.488,i)
    def stage(self):
        # Heel risers, listening counters, kitchen tables, garden benches and sample libraries.
        # The grouping is chosen by how the customer actually examines these objects.
        typ=self.cat; keys=ASSORTMENT[typ]
        if typ in ('home','furniture','garden','toy','sports'):
            self.table(-.33,.695, -.080,1.83,.77,self.linen)
            self.table(.91,.451,.115,.64,.62,WOOD)
            self.product(keys[(self.v+1)%len(keys)],.91,.451,.15,.98)
            for i in range(3):
                self.product(keys[(self.v+i)%len(keys)],-.91+.55*i,.696,-.08,1.05,0,i)
            self.price(-.26,.673,.31)
        else:
            h=self.plinth(.55)
            for i in range(3):
                x=(i-1)*.81;lev=.12+.124*((i+self.v)%3)
                self.roundbox(x,h+lev*.5,-.09,.70,lev,.59,.035,self.linen if i==1 else self.trim)
                self.product(keys[(i+self.v)%len(keys)],x,h+lev+.002,-.11,1.15,0,i)
                self.product(keys[(i+self.v+3)%len(keys)],x,h+.008,.325,.74,0,i+1)
                self.price(x+.21,h+.042,.495,i)
    def island(self):
        { 'food':self.market,'apparel':self.couture,'book':self.library,'electronics':self.appliance,'beauty':self.cosmetics,'cafe':self.tasting,'restaurant':self.tasting,'arcade':self.arcade,'shoes':self.fit_shoes,'music':self.listening,'optics':self.sample_bar,'mobile':self.sample_bar,
         'pharmacy':self.sample_bar,'accessories':self.sample_bar,'gallery':self.media,'cinema':self.media,'service':self.media }.get(self.cat,self.stage)()
    def wall(self):
        # Local depth .44 m, origin at the bottom of the bracket. All stock rests on
        # the continuous shelf, and sits above the 2.24 m clear headroom.
        for x in [-1.52,0,1.52]:
            self.box(x,.33,-.181,.058,.64,.068,STEEL,METAL)
            self.tube((x,.05,-.122),(x,.13,.175),.014,STEEL)
        self.box(0,.369,-.185,3.25,.715,.045,self.coat)
        self.top(0,.149,.0,3.33,.414,.052,WOOD)
        self.box(0,.70,-.052,3.34,.066,.31,self.trim)
        self.box(0,.664,.070,3.25,.013,.019,LIGHT,LAMP)
        for i in range(5):
            x=(i-2)*.568
            key=ASSORTMENT[self.cat][(self.v+i)%len(ASSORTMENT[self.cat])]
            arr=stock(self.cat,(self.v+i)%3,key)
            p=np.concatenate([a['p'] for a in arr.values()])
            dims=p.max(0)-p.min(0)
            sc=min(1.,.40/max(.01,dims[1]),.505/max(.01,dims[0]),.32/max(.01,dims[2]))
            self.product(key,x,.15-sc*p[:,1].min(),-.018-sc*(p[:,2].min()+p[:,2].max())/2,sc,0,self.v+i)
        # To remain clearly readable from the aisle, each rail has its own store-specific
        # strip on the physical rim; per-cell atlas geometry supplies the lettering.
def write_model(target,dep):
    data=dep.arrays()
    with target.open('wb') as f:
        for mi in range(6):
            a=data.get(mi); f.write(struct.pack('<I',len(a) if a is not None else 0))
            if a is not None:f.write(a.tobytes())
def main():
    dest=Path(sys.argv[1]);dest.mkdir(exist_ok=True,parents=True)
    for cat in ASSORTMENT:
        for v in range(3):
            for wall in [False,True]:
                name=f"{cat}_{v}_{'rail' if wall else 'floor'}"
                write_model(dest/(name+'.bin'),Department(cat,v,wall))
        print(cat,flush=True)
if __name__=='__main__':main()
