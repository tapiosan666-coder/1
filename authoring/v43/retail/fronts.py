"""Three-dimensional sign canopies matched to surveyed, installed tenant nameboards."""
from collections import defaultdict,Counter
import math,json,sys,struct
from pathlib import Path
import numpy as np
from showrooms import Salon,Goods,PROGRAMS,PAPER,BLACK,BRASS,LUMINOUS,VENEER,METAL,LAMP,CLOTH,ROOT
from merchandise import DT

class Threshold(Salon):
    def __init__(self,r,measure):
        cat=r['category'];self.coat,self.trim=PROGRAMS[cat][-2:]
        self.family=PROGRAMS[cat][3]
        self.v=r['concept']%3
        self.placed=[]
        Goods.__init__(self,cat,self.v)
        width,height=measure[3:];half=width*.5; top=height*.5; bottom=-top
        # All panels are surveyed horizontal four-corner signs. Their own brand
        # graphic remains on the existing shop wall in the centre of the reveal.
        for edge in (-half,half):
            self.box(edge,0,.025,.050,height+.07,.057,self.trim,METAL)
        self.box(0,bottom-.024,.026,width+.08,.05,.070,self.coat)
        self.box(0,bottom-.036,.055,width-.06,.016,.018,BRASS,METAL)
        # Profile depth and composition are chosen by the trading activity.
        if self.family in ('counter','market'):
            self.marquee(half,top,r)
        elif self.family in ('rail','jewel','mirror','riser'):
            self.loggia(half,top,r)
        elif self.family in ('tech','play','audio','exhibit'):
            self.lightbox(half,top,r)
        else:
            self.lintel(half,top,r)

    def section(self,a,b,curve,width,col,mat):
        # Front-facing closed plank with a wedge or radius in its cross section.
        for j in range(len(curve)):
            k=(j+1)%len(curve)
            y0,z0=curve[j];y1,z1=curve[k]
            self.face([(a,y0,z0),(a,y1,z1),(b,y1,z1),(b,y0,z0)],col,mat)
        self.face([(a,y,z)for y,z in curve[::-1]],col,mat)
        self.face([(b,y,z)for y,z in curve],col,mat)

    def marquee(self,w,top,r):
        projection=[.41,.55,.48][self.v]
        n=max(8,min(22,round(w*2/.29)))
        for i in range(n):
            x=-w-.015+(2*w+.03)*i/n;end=-w-.015+(2*w+.03)*(i+1)/n
            c=(self.coat,PAPER,self.trim)[(i+(self.v%2))%2] if self.v!=2 else (self.coat if i%4<3 else self.trim)
            p=[(top+.188,-.016),(top+.204,.14),(top+.164,projection-.06),(top+.093,projection),(top+.078,projection-.014),(top+.148,projection-.077),(top+.183,.135),(top+.168,-.016)]
            self.section(x,end,p,0,c,CLOTH)
            # Store full canvas returns folded over the sewing bar, with vertical
            # flutes and curved edge in Japanese bakery and café townhouses.
            self.silhouette([(x,top+.098),(end,top+.098),(end,top+.029),(end-.034,top+.008),(x+(end-x)*.50,top-.008),(x+.034,top+.008),(x,top+.029)],(projection-.007,.010),c)
        for side in [-w+.13,w-.13]:
            self.tube((side,top-.065,-.005),(side,top+.076,projection-.028),.013,BRASS)
            self.box(side,top+.025,-.009,.054,.209,.035,self.coat)
        self.box(0,top+.178,.069,2*w+.06,.043,.135,self.trim,VENEER)
        self.box(0,top+.125,.29,2*w*.80,.016,.022,LUMINOUS,LAMP)

    def loggia(self,w,top,r):
        d=.29+.07*self.v
        self.section(-w-.052,w+.052,[(top+.04,-.020),(top+.23,-.020),(top+.22,.13),(top+.135,d),(top+.056,d+.032),(top+.026,d+.018)],0,self.coat,METAL)
        self.box(0,top+.043,d+.022,2*w+.08,.018,.023,BRASS,METAL)
        self.box(0,top+.036,d-.015,2*w-.10,.013,.026,LUMINOUS,LAMP)
        for x in [-w+.15,w-.15]:
            self.box(x,0,.041,.072,top*2-.031,.058,self.trim,VENEER)
            self.box(x,0,.073,.017,top*2-.042,.014,LUMINOUS,LAMP)
        if self.v==2:
            count=max(5,int(w*2/.31))
            for i in range(count+1):
                x=-w+i*(2*w/count)
                self.tube((x,top+.229,.004),(x,top+.103,d+.009),.006,BRASS)

    def lightbox(self,w,top,r):
        self.section(-w-.05,w+.05,[(top+.008,-.022),(top+.27,-.022),(top+.27,.136),(top+.208,.30),(top+.122,.465),(top+.035,.465),(top+.008,.395)],0,self.coat,METAL)
        # Two layers are separated by an actual air gap. Linear emitters give
        # depth to the folded edge from across the mall without new area lights.
        self.box(0,top+.070,.469,2*w+.05,.035,.020,LUMINOUS,LAMP)
        self.box(0,top+.168,.344,2*w-.11,.020,.033,self.trim,METAL)
        nk=max(3,round(w/.42))
        for j in range(nk):
            cx=(j-(nk-1)/2)*min(.72,1.60*w/nk)
            self.tube((cx,top+.118,.448),(cx+.124,top+.21,.28),.013,BRASS)

    def lintel(self,w,top,r):
        # Exposed solid-wood shade baffles with side returns and mitred leading rail.
        d=[.38,.44,.34][self.v]
        self.box(0,top+.102,-.009,2*w+.07,.185,.065,self.coat)
        span=max(5,round(2*w/.30))
        for j in range(span+1):
            x=-w+j*(w*2/span)
            self.section(x-.020,x+.020,[(top+.025,-.02),(top+.173,-.02),(top+.166,.13),(top+.089,d),(top+.048,d+.026)],0,self.trim,VENEER)
        self.box(0,top+.066,d-.039,2*w+.099,.042,.090,self.trim,VENEER)
        self.box(0,top+.062,.118,2*w+.07,.044,.042,self.coat)
        for x in [-.56*w,.56*w]:
            self.box(x,top+.042,.21,min(.84,w*.7),.019,.032,LUMINOUS,LAMP)

def generate(scratch):
    stock=json.loads((ROOT/'source/v37/departments.json').read_text())
    plans={r['id']:r for r in stock}
    brands={r['store_id']:r for r in json.loads((ROOT/'source/v17/brands.json').read_text())}
    measured=json.loads((Path(__file__).parent/'surveyed-boards.json').read_text())
    cells={Path(r[0]).stem:r for r in json.loads((ROOT/'assets/v41/frontages/index.json').read_text())}
    groups=defaultdict(lambda:defaultdict(bytearray));stats=[]
    for shop,fit in measured.items():
        row=plans[shop]; info=brands[shop]
        x,y,z,w,h=fit
        name=f"{row['floor']}_{math.floor(x/48.)}_{math.floor(z/48.)}"
        path,cx,cy,cz,radius=cells[name]
        nx,nz=info['normal']
        rot=np.array([[nz,0,-nx],[0,1,0],[nx,0,nz]])
        case=Threshold(row,fit)
        low=1e8; high=-1e8
        for key,arr in case.arrays().items():
            arr['n']=arr['n']@rot
            arr['p']=arr['p']@rot+np.array([x-cx,y-cy,z-cz])
            low=min(low,float(arr['p'][:,1].min()));high=max(high,float(arr['p'][:,1].max()))
            groups[name][key].extend(arr.tobytes())
        assert low>2.5,(shop,low)
        stats.append([shop,name,round(low,3),round(high,3),case.family])
    out=scratch/'fronts';out.mkdir(exist_ok=True)
    for group,materials in groups.items():
        with (out/(group+'.bin')).open('wb')as f:
            for i in range(10):
                data=materials[i];f.write(struct.pack('<I',len(data)//36));f.write(data)
    (scratch/'fronts.json').write_text(json.dumps(stats,separators=(',',':')))
    assert set(cells)==set(groups)
    print('Fronts',len(stats),'districts',len(groups))
if __name__=='__main__':generate(Path(sys.argv[1]))
