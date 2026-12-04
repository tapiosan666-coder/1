"""Bookbinding, food counters and roof nursery equipment sized for the existing commissioned fittings."""
from pathlib import Path
from collections import Counter
import math,json,struct,sys
import numpy as np
ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/'authoring/v43/retail'))
from showrooms import Salon, Goods, PROGRAMS, DT, PAPER, BLACK, BRASS, MATT, METAL, LAMP, VENEER, MINERAL, LUMINOUS
JACKETS, SECTIONS=11,12

def atlas(tile,cols,rows,inset=(.008,.01,.992,.99)):
    x,y=tile%cols,tile//cols
    l,t,r,b=inset
    return [((x+l)/cols,(y+b)/rows),((x+r)/cols,(y+b)/rows),((x+r)/cols,(y+t)/rows),((x+l)/cols,(y+t)/rows)]

def rect(x,y,z,w,h):
    return [(x-w/2,y-h/2,z),(x+w/2,y-h/2,z),(x+w/2,y+h/2,z),(x-w/2,y+h/2,z)]

def section(g,x,y,z,w,h,tile):
    g.face(rect(x,y,z,w,h),'#ffffff',SECTIONS,atlas(tile,4,8))

def bound_book(g,x,y,z,w,h,t,i,pose='front'):
    """Board, page block, printed spine and jacket; positions use shelf top as datum."""
    cover=atlas(i%32,8,4,(.012,.006,.988,.801))
    spine=atlas(i%32,8,4,(.018,.827,.982,.982))
    spine=[spine[1],spine[2],spine[3],spine[0]]
    cloth=['#793c38','#354b4b','#9b633d','#314858','#82714a','#684452'][i%6]
    pages=['#e8d5b2','#ece0c4','#d6c9af'][i%3]
    if pose=='front':
        g.box(x,y+h/2,z,w,h,t,cloth)
        g.box(x+w*.003,y+h/2,z,w*.979,h+.001,t*.70,pages)
        g.face(rect(x,y+h/2,z+t*.5+.0008,w,h),'#ffffff',JACKETS,cover)
    elif pose=='spine':
        g.box(x,y+h/2,z,t,h,w,cloth)
        g.box(x,y+h*.5,z-.002,t*.71,h+.001,w*.975,pages)
        face=rect(x,y+h*.5,z+w*.5+.0008,t,h)
        g.face(face,'#ffffff',JACKETS,spine)
    else:
        g.box(x,y+t/2,z,w,t,h,cloth)
        g.box(x,y+t*.5,z,w+.0005,t*.72,h*.979,pages)
        g.face([(x-w/2,y+t+.0008,z+h/2),(x+w/2,y+t+.0008,z+h/2),(x+w/2,y+t+.0008,z-h/2),(x-w/2,y+t+.0008,z-h/2)],'#ffffff',JACKETS,cover)

class Shop(Salon):
    def reading(self):
        if self.cat!='book':return super().reading()
        self.shell(.40)
        for tier,(base,z,w,d) in enumerate([(.429,.309,2.55,.35),(.63,-.010,2.55,.32),(.924,-.322,2.55,.295)]):
            self.box(0,(base+.39)/2,z,w,base-.39,d,self.trim,VENEER)
            self.box(0,base-.007,z,w+.027,.023,d+.022,'#b28858',VENEER)
            self.box(0,base+.013,z+d/2,w,.025,.013,BRASS,METAL)
            if tier==0:
                for k in range(6):
                    x=-1.05+k*.414
                    for j in range(2+(k+self.v)%4):
                        bound_book(self,x+.008*(j%2),base+.004+j*.025,z,.166+(k%3)*.013,.238,.025,(self.v*9+k*3+j)%32,'flat')
                    if k%2==self.v%2:
                        self.box(x+.124,base+.028,z+.094,.058,.053,.020,'#fbefd2')
            else:
                for k in range(10):
                    x=-1.102+k*.244
                    h=(.270 if tier==1 else .305)+.032*((k+self.v)%3)
                    idx=(tier*12+k+7*self.v)%32
                    if (k+2*self.v+tier)%4==0:
                        # Contiguous bound volumes with text along individual spines.
                        for j in range(5):
                            bound_book(self,x-.076+.038*j,base+.005,z+.029,.146,h-.031*(j%2),.034,idx+j,'spine')
                    else:
                        bound_book(self,x,base+.005,z+.034,.163+(k%3)*.017,h,.030,idx)
                        self.box(x,base+.110,z-.003,.084,.206,.035,self.coat)
        self.box(0,.267,.495,.69,.16,.016,self.trim,VENEER)
        section(self,0,.267,.505,.65,.145,list(PROGRAMS).index('book'))
    def wall(self):
        if self.cat!='book' and self.cat!='shoes':return super().wall()
        self.box(0,.362,-.181,3.27,.715,.043,self.coat)
        for x in (-1.618,1.618):
            self.box(x,.373,-.02,.028,.714,.35,self.trim,VENEER)
        if self.cat=='book':
            for row,base in enumerate([.069,.392]):
                self.box(0,base-.012,.0,3.25,.028,.38,self.trim,VENEER)
                for k in range(16):
                    x=-1.50+k*.20;i=(k+row*17+self.v*9)%32
                    if (k+row)%3==0:
                        for j in range(5):bound_book(self,x-.065+j*.032,base,.013,.128,.22+.01*(j%3),.029,i+j,'spine')
                    else:bound_book(self,x,base,.005,.152+(k%2)*.027,.206+.019*(k%4),.025,i)
        else:
            for k in range(5):
                x=(k-2)*.61;base=.115+.10*(k%2)
                self.slab(x,base,.0,.58,.37,.05,self.trim,VENEER)
                self.arrange(self.items[(k+self.v)%3],x,base+.002,.025,(.49,.38,.285),(-1+k%3)*.19,k+self.v)
            section(self,0,.60,-.150,1.10,.22,list(PROGRAMS).index(self.cat))
        self.box(0,.723,-.014,3.31,.033,.40,self.trim,VENEER)
        self.box(0,.701,.155,3.21,.012,.014,LUMINOUS,LAMP)
    def food_hall(self):
        if self.v==0:
            from stock import central_harvest
            central_harvest(self)
        else:
            super().food_hall()
    def food_service(self):
        if self.v==0 and self.cat=='cafe':
            from counter import serve
            serve(self)
            return
        if self.v==0:
            super().food_service()
            self.box(.72,.530,.488,.76,.260,.011,self.coat)
            section(self,.72,.530,.496,.71,.227,list(PROGRAMS).index(self.cat))
            return
        # A stepped patisserie counter and an open order pass use different fixtures.
        h=self.shell(.853)
        if self.cat=='cafe':
            self.plate(-.94,1.43,-.293,.58,.388)
            self.tube((-.94,.856,-.325),(-.94,1.58,-.325),.021,BRASS)
            self.arrange('espresso',-.84,h+.004,.07,(.69,.5,.55),-.04)
            self.arrange('grinder',-.36,h+.004,-.165,(.28,.45,.30),0)
            for i,(x,z,k) in enumerate([(.19,.22,'croissants'),(.65,.22,'cake'),(1.04,.22,'sandwich'),(.31,-.13,'cake'),(.86,-.13,'croissants')]):
                base=h+(.05 if i<3 else .215)
                self.slab(x,base,z,.40,.30,.038,self.trim,VENEER)
                self.arrange(k,x,base+.005,z,(.355,.209,.265),i*.09)
                self.ticket(x,base,.409 if i<3 else .04,k)
            for xx in (-.067,1.204):
                self.tube((xx,h,-.37),(xx,h+.56,-.37),.014,BRASS)
                self.tube((xx,h+.56,-.37),(xx,h+.53,.35),.012,BRASS)
            self.slab(.568,h+.555,-.006,1.32,.759,.032,self.trim,VENEER)
            self.box(.568,h+.522,.279,1.245,.012,.018,LUMINOUS,LAMP)
        else:
            self.box(-.80,1.31,-.381,.847,.802,.043,self.coat)
            section(self,-.80,1.55,-.355,.795,.23,list(PROGRAMS).index(self.cat))
            self.plate(-.80,1.214,-.341,.536,.320)
            self.arrange('pot',-.87,h+.005,.10,(.59,.445,.475),.13,self.v)
            self.arrange('pan',-.34,h+.005,-.06,(.428,.315,.408),-.12)
            for j,k in enumerate(['sushi','ramen','bento','curry']):
                x=.18+(j%2)*.72;z=.24-(j//2)*.38
                base=h+.045+(.135 if j>1 else 0)
                self.slab(x,base,z,.676,.323,.034,self.trim,VENEER)
                self.arrange(k,x,base+.008,z,(.533,.224,.29),0)
            for x in (.06,1.12):self.tube((x,h,-.397),(x,1.75,-.397),.019,BRASS)
            self.box(.59,1.72,-.18,1.19,.094,.52,self.coat)
            self.box(.59,1.665,-.047,1.05,.01,.045,LUMINOUS,LAMP)
    def living(self):
        if self.cat!='garden':return super().living()
        # Open florist's potting bench. Flower heads and branching stems have a real silhouette.
        self.horse(-.48,.746,-.09,1.54,.722)
        self.horse(.86,.512,.043,.747,.729)
        for i in range(4):
            x=-.956+.285*i
            self.profile(x,.746,-.11,[(0,.059),(.012,.066),(.13,.096),(.147,.098),(.151,.088)],['#a46647','#d7c1a4','#62796d'][i%3],(1,1),12)
            for j in range(5):
                a=(j+i*.31)*math.tau/5;ex=x+.077*math.cos(a);ez=-.11+.077*math.sin(a);top=.997+.05*math.sin(2*a)
                self.tube((x,.866,-.11),(ex,top,ez),.0035,'#587455',MATT)
                self.leaf(x,.895,-.11,ex-x,.046,ez+.11,.012,'#617a4b')
                for t in range(5):
                    b=t*math.tau/5
                    self.leaf(ex,top,ez,.033*math.cos(b),.012,.033*math.sin(b),.013,['#c88678','#efd3a6','#b599a8'][i%3])
                self.profile(ex,top,ez,[(0,.009),(.009,.007)],'#c99a46',(1,1),6)
        self.arrange('sprayer',.817,.513,.059,(.445,.517,.404),.30)
        self.arrange('herbs',-.531,.746,.156,(.32,.199,.163),0)
        self.ticket(.868,.519,.365,'sprayer')

def write_mesh(path,parts):
    with path.open('wb') as f:
        for k in range(13):
            data=parts.get(k,b'');f.write(struct.pack('<I',len(data)//36));f.write(data)
def make(scratch, scans):
    Shop.scan_root=str(scans)
    folder=scratch/'model';folder.mkdir(parents=True,exist_ok=True)
    for f in sorted((ROOT/'assets/v42/retail/models').glob('*.res')):
        if f.stem.startswith('shelf_'):continue
        cat,v,kind=f.stem.split('_')
        if kind=='rail' and cat not in ('shoes','book'):continue
        if kind=='floor' and cat not in ('book','cafe','restaurant','garden') and not (cat=='food' and v=='0'):continue
        d=Shop(cat,int(v),kind=='rail')
        write_mesh(folder/(f.stem+'.bin'),d.data)
if __name__=='__main__':make(Path(sys.argv[1]),Path(sys.argv[2]))
