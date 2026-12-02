"""Build retail-specific bench, trade counter and merchandise meshes with metre dimensions."""
import json,math,random,sys
from pathlib import Path
import numpy as np
from posters import build
from covers import build as book_jackets
root=Path(__file__).resolve().parents[4];out=Path(sys.argv[1]);sites=json.loads((out/'sites.json').read_text())
build(sites,out/'print.png');book_jackets(out/'covers.png')
def rgb(h):
    return tuple(round((int(h[i:i+2],16)/255/12.92 if int(h[i:i+2],16)/255<=.04045 else ((int(h[i:i+2],16)/255+.055)/1.055)**2.4),5) for i in (0,2,4))
materials={'stone':'d7cdb4','ivory':'ede6d8','brass':'ad9364','oak':'a67a4e','oak2':'79523e','iron':'424748','charcoal':'363c37','cloth':'b76148','blue':'587786','green':'63846c','cream':'ddc596','rose':'b27f7f','navy':'455a64','yellow':'d1a356'}
class Kit:
 def __init__(self,rng,v):
    self.data=[[],[],[],[]]; self.scans=[];self.boxes=[];self.face=None;self.rng=rng;self.v=v
    self.c=('green','blue','cloth')[v];self.light=('ivory','cream','stone')[v]
 def tri(self,p,q,r,c,maxnorm=None):
    a,b,d=np.asarray(p),np.asarray(q),np.asarray(r);n=np.cross(b-a,d-a)
    if np.linalg.norm(n)<1e-8:return
    n=n/np.linalg.norm(n)
    if maxnorm is not None and np.dot(n,maxnorm)<0: q,r=r,q;n=-n
    col=rgb(materials.get(c,c)); self.data[0].extend(round(float(x),4) for a in [p,r,q] for x in a)
    self.data[1].extend(round(float(x),4) for _ in range(3) for x in n);self.data[2].extend(col*3)
 def quad(self,p,q,r,s,c,n=None):self.tri(p,q,r,c,n);self.tri(p,r,s,c,n)
 def solid(self,x,y,z,w,h,d,c,bevel=.025):
    # Chamfered footprint, routed edges; bottom at y.
    b=min(bevel,w*.15,d*.15);a=w/2;e=d/2
    rim=[(-a+b,-e),(a-b,-e),(a,-e+b),(a,e-b),(a-b,e),(-a+b,e),(-a,e-b),(-a,-e+b)]
    pts=[(x+u,z+v) for u,v in rim]
    for i,(px,pz) in enumerate(pts):
        qx,qz=pts[(i+1)%len(pts)]; n=(qz-pz,0,-qx+px)
        self.quad((px,y,pz),(qx,y,qz),(qx,y+h,qz),(px,y+h,pz),c,n)
        self.tri((x,y+h,z),(px,y+h,pz),(qx,y+h,qz),c,(0,1,0))
        self.tri((x,y,z),(qx,y,qz),(px,y,pz),c,(0,-1,0))
 def tube(self,p,q,rad,c,n=9):
    a=np.asarray(p,float);b=np.asarray(q,float);u=b-a;u/=np.linalg.norm(u)
    axis=np.array((0,0,1)) if abs(u[2])<.9 else np.array((0,1,0))
    h=np.cross(u,axis);h/=np.linalg.norm(h);k=np.cross(u,h)
    rim=[rad*(h*math.cos(i*math.tau/n)+k*math.sin(i*math.tau/n)) for i in range(n)]
    for i,l in enumerate(rim):
        m=rim[(i+1)%n];self.quad(a+l,b+l,b+m,a+m,c,l+m)
        self.tri(a,a+m,a+l,c,-u);self.tri(b,b+l,b+m,c,u)
 def box(self,x,y,z,w,h,d):self.boxes.append([x,y+h*.5,z,w,h,d])
 def scan(self,model,x,y,z,size,yaw=0):self.scans.append([model,x,y,z,size,yaw])
 def ledge(self,x,z,w,d,h,frame='oak'):
    self.solid(x,h-.072,z,w,.072,d,'stone',.055)
    for a in (-1,1):
      for b in (-1,1):
        px=x+a*(w*.42);pz=z+b*d*.32;self.tube((px,.045,pz),(px,h-.07,pz),.033,'brass')
    self.box(x,0,z,w,h,d)
 def spine(self,x,z,w,h,d,c):
    self.solid(x,.055,z,w,.08,d,'charcoal')
    self.solid(x,.13,z,w-.08,h-.19,d-.04,c,.065)
    self.solid(x,h-.08,z,w+.01,.08,d+.03,self.light,.07)
    self.box(x,.04,z,w,h-.04,d)
 def poster(self,x,y,z,w):
    h=w*2/3; self.solid(x,y-.045,z-.034,w+.092,h+.09,.06,'oak2');self.face=[x-w*.5,y,z+.003,w,h]
 def canopy(self,x,z,w,d,h):
    # A pleated pitched awning with stitched valance and slender supports.
    for a in [-1,1]:
        px=x+a*(w/2-.13);self.tube((px,.07,z-.29*d),(px,h-.04,z-.29*d),.036,'brass')
        self.tube((px,h-.55,z-.29*d),(px,h-.18,z+.42*d),.024,'brass')
    for j in range(12):
        a=x-w/2+j*w/12;b=x-w/2+(j+1)*w/12
        hi=(h-.12 if j%2 else h-.10)
        self.quad((a,h,z-.45*d),(b,h,z-.45*d),(b,hi-.15,z+.47*d),(a,hi-.15,z+.47*d),self.c if j%2 else self.light,(0,1,0))
        self.quad((a,hi-.14,z+.47*d),(b,hi-.14,z+.47*d),(b,hi-.25,z+.47*d),(a,hi-.24,z+.47*d),self.c if j%2 else self.light,(0,0,1))
 def stool(self,x,z,h):
    for dx,dz in [(-.15,-.12),(.15,-.12),(0,.17)]:self.tube((x+dx,0,z+dz),(x+dx*.70,h,z+dz*.70),.023,'brass')
    self.tube((x,h-.04,z),(x,h+.025,z),.22,'oak',20);self.box(x,0,z,.40,h,.41)
 def book(self,x,y,z,w,h,d,c):
    self.solid(x,y,z,w,h,d,'ivory',.003);self.solid(x,y+h-.006,z,w+.012,.012,d+.012,c,.003)
 def catalog(self,x,y,z,w):
    self.poster(x,y,z,w)
 def carton(self,x,y,z,w,h,d):
    self.solid(x,y,z,w,h,d,'cream');self.solid(x,y+.004,z+d/2+.002,.028,h-.012,.005,'ivory')
    self.solid(x,y+h,z,.032,.004,d+.004,'ivory');self.solid(x+w*.24,y+h*.25,z+d/2+.004,w*.21,.035,.003,'stone')
 def build(self,typ):
    col=self.c;v=self.v
    if typ=='harvest':
        self.canopy(-.32,-.1,4.95,1.59,2.78);self.spine(-.48,.05,3.72,.77,1.01,'oak2')
        for k,model in enumerate(['food_apple_01','food_avocado_01','food_pears_asian_01']):
            x=-1.69+k*1.13;self.solid(x,.774,.07,1.04,.045,.78,'oak')
            for a in [-1,1]:
                self.solid(x+a*.505,.81,.07,.038,.13,.78,'oak2')
                self.solid(x,.81,.07+a*.371,1.0,.088,.034,'oak2')
            for du in [-.32,-.105,.13,.32]:
                for dz in [-.15,.105]:
                    self.scan(model,x+du,.822,.07+dz,.164+self.rng.random()*.038,self.rng.random()*math.tau)
        self.solid(2.03,.045,-.38,.64,1.05,.64,'green');self.scan('potted_plant_04',2.03,1.095,-.38,.59)
        self.poster(-.45,1.45,-.70,1.62)
    elif typ=='terrace':
        # Café terrace: a fabric parasol, curved banquette and marble-topped café tables.
        x=1.02;z=-.04;self.tube((x,0,z),(x,.06,z),.25,'iron',20)
        self.tube((x,.06,z),(x,2.84,z),.033,'brass')
        for a in range(12):
            u=a*math.tau/12;m=(a+.5)*math.tau/12;t=(a+1)*math.tau/12
            o=(x,2.80,z);l=(x+1.28*math.cos(u),2.43,z+.85*math.sin(u))
            mid=(x+1.24*math.cos(m),2.40,z+.83*math.sin(m));right=(x+1.28*math.cos(t),2.43,z+.85*math.sin(t))
            tone=self.light if a%3==1 else self.c
            self.tri(o,mid,l,tone,(0,1,0));self.tri(o,right,mid,tone,(0,1,0))
            self.tube((x,2.65,z),l,.012,'brass',5)
            for aa,bb in [(l,mid),(mid,right)]:self.quad(aa,bb,(bb[0],bb[1]-.09,bb[2]),(aa[0],aa[1]-.09,aa[2]),tone,(math.cos(m),0,math.sin(m)))
        for dx in [-.75,.6]:
            px=x+dx;self.tube((px,.04,.07),(px,.73,.07),.035,'brass');self.tube((px,.71,.07),(px,.77,.07),.325,'ivory',24)
            self.stool(px,.59,.43)
            self.tube((px,.77,.07),(px,.845,.07),.048,'stone');self.scan('carved_wooden_plate',px+.15,.77,.071,.18,.18)
            self.box(px,0,.07,.63,.77,.63)
        self.spine(-1.69,-.12,1.33,.84,.86,'oak');self.scan('carrot_cake',-1.73,.84,-.1,.38)
        self.poster(-1.7,1.20,-.66,1.40)
    elif typ=='coffee':
        self.canopy(-.95,-.12,3.32,1.52,2.82); self.spine(-.9,0,3.18,.92,1.04,'oak')
        for j in range(17):self.solid(-2.36+j*.177,.16,.53,.026,.68,.016,'oak2',.004)
        self.solid(-1.41,.95,-.05,.79,.47,.40,'iron');self.solid(-1.41,1.22,.14,.84,.10,.16,'brass')
        for i in (-1,1):
            x=-1.42+i*.21;self.tube((x,1.26,.22),(x,1.10,.22),.025,'brass')
            self.tube((x,.94,.24),(x,1.035,.24),.055,'ivory')
        self.scan('carrot_cake',-.48,.93,.1,.32);self.scan('strawberry_chocolate_cake',.05,.93,.11,.33)
        self.ledge(1.74,-.18,1.22,.74,1.01); self.stool(1.39,.55,.71);self.stool(2.09,.55,.71)
        self.poster(-.88,1.33,-.61,1.58)
    elif typ=='press':
        self.spine(-1.29,-.35,1.99,.48,.92,'navy')
        for j in range(3):
            z=.007-j*.25;h=.58+j*.28;self.solid(-1.29,.48,z,1.89,h-.45,.2,'oak')
            for i in range(6):
                c=['blue','rose','green','cream','cloth'][(i+j+v)%5]
                self.solid(-2.06+i*.306,h,z,.26,.27+.04*((i+j)%3),.032,c)
                self.solid(-2.06+i*.306,h+.12,z+.017,.17,.023,.003,'ivory')
        self.ledge(1.11,-.06,2.49,.88,.85)
        for j in range(5):
            for k in range(2+j%3):self.book(.21+j*.43,.85+k*.024,-.01,.31,.023,.44,['navy','green','rose','cloth','oak'][j])
        self.scan('book_encyclopedia_set_01',1.82,.85,-.22,.54);self.poster(-1.25,1.53,-.69,1.46)
    elif typ=='textile':
        self.spine(1.61,-.16,1.54,.81,.87,'stone')
        for j in range(4):
            self.solid(1.42,.81+.053*j,-.015,.72,.053,.48,['rose','cream','navy','green'][(j+v)%4],.04)
        self.scan('fishermans_hat',2.08,.81,-.22,.39,.71)
        self.solid(-1.06,.019,-.05,2.84,.11,1.02,'oak2',.09)
        for x in [-2.32,.21]:
            self.tube((x,.13,-.02),(x,2.09,-.02),.029,'brass')
        self.tube((-2.32,2.09,-.02),(.21,2.09,-.02),.031,'brass');self.box(-1.06,.025,-.05,2.84,2.08,1.02)
        for j in range(8):
            x=-2.08+j*.295;c=['cream','blue','green','rose','ivory','navy'][(j+v)%6];long=j%3==0
            self.tube((x,2.09,-.02),(x,1.95,-.02),.009,'iron',5)
            for s in [-1,1]:self.tube((x,1.96,-.02),(x+s*.086,1.77,-.02+s*.22),.011,'oak',5)
            # Suspended garments angled to the walkway, pleated across their width.
            yy=.75 if long else 1.06
            for p in range(8):
                t0=-1+p*.25;t1=t0+.25
                def g(t,side):
                    role=abs(t);z=-.02+t*.27;dx=t*.108+.025*math.cos(t*14+j)
                    return (x+dx+.033*side,yy+.03*math.cos(t*7+j),z),(x+t*.085+.031*side,1.86-role*.15,z*.85)
                lo,hi=g(t0,1);lo2,hi2=g(t1,1);self.quad(lo,lo2,hi2,hi,c,(1,0,.1))
                lo,hi=g(t0,-1);lo2,hi2=g(t1,-1);self.quad(lo,lo2,hi2,hi,c,(-1,0,.1))
        self.poster(1.54,1.23,-.65,1.47)
    elif typ=='domestic':
        self.ledge(-.99,-.06,2.7,1.03,.84); self.spine(1.51,-.12,1.8,.5,.89,'oak')
        for i,(key,x,z,y,sc) in enumerate([('ceramic_vase_01',-1.76,-.24,.84,.50),('carved_wooden_plate',-.94,.17,.84,.47),('wooden_bowl_01',-.21,-.07,.84,.53),('ceramic_vase_03',1.73,.02,.50,.57),('desk_lamp_arm_01',1.10,-.24,.50,.86)]):self.scan(key,x,y,z,sc,i*.46)
        self.poster(-1.08,1.43,-.71,1.65)
    elif typ in ('botany','arbor'):
        if typ=='arbor':
            # The garden has a shade trellis at the back of the bay instead of a closed roof.
            for x in (-2.24,1.98):
                self.solid(x,.02,-.62,.083,2.38,.084,'oak2')
                self.box(x,0,-.62,.09,2.40,.09)
            self.solid(-.13,2.37,-.62,4.45,.10,.10,'oak')
            for j in range(16):
                self.solid(-2.27+j*.287,2.46,-.25,.068,.07,.94,self.light)
            for j in range(7):
                px=-2.12+j*.676
                self.tube((px,2.29,-.59),(px,2.42,-.08),.019,'brass',5)
        for j in range(3):
            x=-1.64+j*.98;h=[.48,.79,.37][(j+v)%3];self.spine(x,-.28,.91,h,.96,'oak2')
            self.scan(['potted_plant_01','potted_plant_04','potted_plant_01'][j],x,h,-.28,[.95,1.10,.83][j],j+v*.6)
        self.ledge(1.61,-.04,1.53,.68,.48);self.poster(-.67,1.62,-.72,1.42)
    elif typ=='collection':
        self.spine(-1.32,-.42,2.15,1.85,.78,'iron')
        for j in range(4):
          for k in range(3):
            x=-2.09+j*.52;y=.21+k*.49;self.solid(x,y,-.022,.486,.454,.022,['blue','oak2','green'][v])
            self.solid(x+.19,y+.19,-.005,.029,.084,.022,'brass')
        self.ledge(1.34,.02,2.05,.99,.92)
        for j in range(4):
            self.carton(.77+(j%2)*.64,.92+int(j/2)*.22,-.1,.49,.218,.4)
        # Kraft reels in a brass cradle, serrated cutter and dispenser on the wrapping bench.
        for x in (1.79,2.20):self.tube((x,.928,-.09),(x,1.25,-.09),.019,'iron',7)
        self.tube((1.76,1.19,-.09),(2.23,1.19,-.09),.023,'brass')
        for j in range(3):
            x=1.80+j*.135;self.tube((x,1.19,-.09),(x+.11,1.19,-.09),.103,['cream','rose','green'][j])
        self.solid(1.99,.931,.12,.47,.031,.043,'iron')
        self.poster(1.35,1.55,-.71,1.44)
    elif typ=='footwear':
        # A staggered side display lets visitors see the heel, upper, eyelets and tread.
        self.spine(-.11,-.22,4.72,.62,.95,'oak')
        for j in range(6):
            x=-2.01+j*.73;h=.62+([.315,.139,.003][(v+j)%3])
            self.solid(x,.62,-.107,.65,h-.62+.035,.58,self.light)
            for k in [-1,1]:
                z=-.11+k*.115;y=h+.035;c=['ivory','navy','cloth','green'][(j+v)%4]
                self.solid(x,y,z,.37,.042,.144,'stone',.06)
                sections=[(-.174,.054,.089),(-.125,.072,.138),(-.065,.072,.145),(.022,.070,.107),(.107,.065,.068),(.168,.046,.054)]
                for m in range(len(sections)-1):
                    a,wa,ha=sections[m];b,wb,hb=sections[m+1]
                    for sign in [-1,1]:
                        self.quad((x+a,y+.04,z+sign*wa),(x+b,y+.04,z+sign*wb),(x+b,y+hb,z+sign*wb*.55),(x+a,y+ha,z+sign*wa*.55),c,(0,0,sign))
                    self.quad((x+a,y+ha,z-wa*.55),(x+b,y+hb,z-wb*.55),(x+b,y+hb,z+wb*.55),(x+a,y+ha,z+wa*.55),c,(0,1,0))
                for a in range(3):
                    px=x-.001+a*.021;hy=y+.114-a*.008
                    self.tube((px,hy,z-.038),(px+.010,hy-.006,z+.036),.0045,'cream',5)
        self.poster(-.04,1.43,-.68,1.64)
    elif typ=='cosmetic':
        self.spine(-.12,-.16,4.38,.92,.93,'stone')
        for px in (-1.70,-1.03,-.36):
            self.tube((px,.93,-.27),(px,1.24,-.27),.022,'brass')
            self.tube((px,1.42,-.27),(px,1.42,-.245),.215,'brass',24)
            self.tube((px,1.42,-.243),(px,1.42,-.236),.197,'c2d9d8',24)
            for i in range(3):
                x=px+(i-1)*.14
                self.tube((x,.92,.01),(x,1.006,.01),.048,'navy',10)
                self.tube((x,1.006,.01),(x,1.045,.01),.036,'brass',12)
                self.tube((x,1.045,.01),(x+.003,1.093+i*.019,.01),.029,['rose','cloth','oak2'][i])
        for j in range(4):
            x=.47+j*.40;self.solid(x,.927,-.08,.29,.043,.46,'brass')
            for k in range(2):
                self.tube((x,.97,-.18+k*.20),(x,1.02,-.18+k*.20),.094,'navy',16)
                self.tube((x,1.02,-.18+k*.20),(x,1.024,-.18+k*.20),.076,['cream','rose','oak','stone'][(j+k)%4],16)
        self.poster(.95,1.31,-.67,1.56)
    elif typ=='tabletop':
        self.ledge(-.95,-.07,2.58,.9,.83);self.spine(1.57,-.18,1.70,.62,.94,'green')
        for j in range(6):
            for k in range(5):
                x=-1.82+j*.158;z=-.38+k*.155;self.solid(x,.832,z,.157,.021,.154,'oak2' if (j+k)%2 else self.light,.004)
                if k in (0,4) and j%3!=v:self.tube((x,.85,z),(x,.904,z),.050,'ivory' if k==4 else 'navy',14)
        for j in range(6):
            x=-.42+(j%2)*.24;k=j//2
            self.solid(x,.84+.105*k,-.02,.19,.105,.20,['navy','cloth','green','cream','blue','rose'][(j+v)%6],.016)
        self.scan('rubber_duck_toy',1.40,.62,.02,.36,.43)
        self.scan('gamepad',1.94,.62,-.16,.3,-.19)
        self.poster(-1.03,1.43,-.67,1.56)
    elif typ=='sound':
        self.spine(.62,-.1,3.07,.76,1.01,'navy')
        for x in [-.38,1.68]:
            self.solid(x,.77,-.17,.38,.65,.36,'oak2')
            for yy,rr in [(.99,.13),(1.23,.06)]:
                self.tube((x,yy,.014),(x,yy,.041),rr,'charcoal',24)
                self.tube((x,yy,.04),(x,yy,.052),rr*.35,'iron',14)
        self.scan('portable_cassette_player',.66,.77,.05,.55,.17);self.scan('gamepad',1.11,.77,.14,.21,-.15)
        self.stool(-1.9,.12,.57);self.poster(.55,1.45,-.68,1.52)
    else:
        self.ledge(-1.17,-.08,2.4,.95,.84);self.spine(1.31,-.20,1.79,.56,1.0,'navy')
        for k in range(3):
            x=-1.91+k*.75;self.tube((x,.84,.05),(x,.89,.05),.143,'iron',18)
            self.scan(['football','baseball_01','american_football'][k],x,.889,.05,[.35,.18,.41][k],.37+k)
        self.solid(1.29,.57,-.16,.99,.24,.63,'oak')
        self.scan('fishermans_hat',1.31,.812,-.15,.45);self.poster(1.30,1.38,-.70,1.57)
    # Printed plates sit on freestanding, rear braced hardwood easels.
    x,y,z,w,h=self.face
    for a in [.09,.91]:
        self.tube((x+w*a,.018,z-.06),(x+w*a,y+.08,z-.06),.028,'iron')
        self.box(x+w*a,.015,z-.06,.055,y+.04,.055)
    return {'p':self.data[0],'n':self.data[1],'c':self.data[2],'scan':self.scans,'box':self.boxes,'face':self.face}
kits={}
for typ in sorted({r['fixture'] for r in sites}):
    for v in range(3):
        k=f'{typ}_{v}';kits[k]=Kit(random.Random(452+v),v).build(typ)
(out/'kits.json').write_text(json.dumps(kits,separators=(',',':')))
print(len(sites),'sites', len(kits),'kits',sum(len(k['p'])//9 for k in kits.values()),'triangles')
