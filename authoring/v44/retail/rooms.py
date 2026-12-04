"""Construct full-height tenant finishes on surveyed walls and ceiling islands on surveyed soffits.

Rooms and counters retain their structural collision and openings. All triangles are
baked in store-local spatial cells. No floor obstacles or per-frame decorators.
"""
import json,math,sys,zlib,csv
from pathlib import Path
from collections import defaultdict,Counter
import numpy as np
from interiors import Goods,PROGRAMS,ROOT,MATT,METAL,MINERAL,VENEER,LAMP,PAPER,BRASS,LUMINOUS,DT,section,rect,write_mesh

def data(path):return json.loads((ROOT/path).read_text())
def ident(s):return zlib.crc32(s.encode())
def linspace_indices(n,limit):
    return list(dict.fromkeys(round(i) for i in np.linspace(0,n-1,min(n,limit)))) if n and limit>0 else []
market=['#b89169','#84a1a1','#ac8564','#a27e6c','#9da38b','#af9e83','#b3c3bd','#b18a80']
# A shop's section identifier is based on the actual nearest fitted department,
# with storewide branding on walls without specialist stock beside them.
def department(floor_site,point):
    if not floor_site:return 5
    d=min(floor_site,key=lambda item:math.dist(item[:2],point))
    return d[2]
class Finish(Goods):
    def __init__(self,category):
        super().__init__(category,0)
        _,_,_,self.family,_,self.coat,self.trim=PROGRAMS[category]
    def sheet(self,x,y,z,w,h,colour,mat=MATT):
        self.face(rect(x,y,z,w,h),colour,mat)
    def fascia(self,w,h,k,wing,part):
        """Shallow wall joinery; lowest furnishings never occupy customer floor."""
        frac=.097 if wing=='C' else .11
        body=['#c9b69e','#cfc1aa','#cec1ad','#c7baa5'][k%4]
        if self.cat=='food': self.market_wall(w,h,k,part);return
        p=self.family
        self.sheet(0,h*.50,.023,w,h-.016,body)
        dado=min(1.16,h*.29)
        self.sheet(0,dado*.52,.033,w,dado*.96,self.trim,VENEER)
        self.sheet(0,dado+.018,.038,w,.042,'#a38b67',METAL)
        self.sheet(0,.064,.038,w,.112,'#635b50')
        if p in ('library','room','rail','riser','active','greenhouse'):
            # A two-sided reveal returns upper volumes at a different depth from the plinth.
            top=h-.167
            self.box(0,top+.025,.087,w,.069,.143,self.trim,VENEER)
            self.box(0,top-.026,.117,w-.10,.016,.060,'#fff0cd',LAMP)
            for sign in (-1,1):
                self.box(sign*(w/2-.092),(h+2.18)/2,.094,.083,h-2.18,.142,'#ad8e68',VENEER)
            self.sheet(0,(top+2.31)/2,.039,w-.235,max(.19,top-2.31),['#aa8764','#c4aa8b','#b79574'][k%3],VENEER)
            # Upper transom openings are inset textile/acoustic infill, never a fake door.
            n=max(3,int(w/.69))
            for j in range(n):
                x=(j+.5-n*.5)*(w-.30)/n
                self.box(x,(top+2.37)/2,.076,.041,max(.18,top-2.37),.058,body,VENEER)
        elif p in ('counter','market','mirror','apothecary','jewel'):
            # Warm atrium canopy and a scalloped edge over service/mirror counters.
            self.sheet(0,2.01,.038,w,1.22,['#d0bc9d','#d8c6b5','#c0ada4'][k%3])
            self.box(0,h-.12,.102,w,.105,.17,self.coat)
            self.box(0,h-.181,.128,w-.11,.021,.054,'#fff0d8',LAMP)
            n=max(3,int(w/.72));tone='#cfb696'
            for j in range(n):
                x=(j+.5-n/2)*(w-.12)/n
                for j2 in range(5):
                    a=math.pi*j2/5;b=math.pi*(j2+1)/5;rx=(w-.12)/n*.485;ry=min(.65,h*.12)
                    y=h-.91
                    self.face([(x,y,.056),(x+rx*math.cos(a),y+ry*math.sin(a),.056),(x+rx*math.cos(b),y+ry*math.sin(b),.056)],tone)
        else:
            top=h-.165
            self.sheet(0,(top+2.20)/2,.040,w-.10,top-2.20,'#708188' if p in ('tech','audio','play') else '#877c70')
            for n in range(5):
                y=2.27+n*max(.1,h-2.58)/5
                self.box(0,y,.092,w-.12,.023,.106,'#455355',METAL)
            self.box(0,top,.084,w,.118,.162,self.coat)
            self.box(0,top-.083,.104,w-.11,.021,.078,'#e1eddf',LAMP)
        if k%3==0 and h>=3.55:
            wsign=min(2.24,w*.61);cy=min(h-.63,3.42)
            self.box(0,cy,.128,wsign+.055,.508,.053,self.coat)
            section(self,0,cy,.157,wsign,.46,list(PROGRAMS).index(self.cat))
    def market_wall(self,w,h,k,part,upper=False):
        colour=market[part];top=h-.18
        mid=min(2.73,h-.505)
        if not upper:
            self.sheet(0,h*.50,.024,w,h-.008,'#c8bd9f')
            # Low ceramic tiles have real divided joints, thin enough to clear the surveyed traffic plane.
            tw=w/7;th=.255
            for row in range(8):
                y=.096+row*th
                for col in range(7):
                    x=(col-3)*tw
                    shade=[colour,'#c3bca6','#d1cab3','#beb49b'][0 if (row*3+col+k)%8>2 else 1+(row+col)%3]
                    self.sheet(x,y+th*.5,.031,tw-.012,th-.010,shade)
            self.sheet(0,.044,.034,w,.083,'#5c6052')
            self.sheet(0,2.158,.038,w,.047,'#927d5b',METAL)
            # Section spandrel, letter board and a clerestory-shaped diffusion band above.
            mid=min(2.73,h-.505);hband=min(.92,max(.42,h-2.29))
            self.sheet(0,mid,.046,w,hband,'#755d48' if part in (0,2,3,5) else '#536568',VENEER)
        else:
            # Preserve the free opening and the cold cabinet underneath.
            self.sheet(0,(3.0+top)*.5,.024,w,top-3.0,'#c8bd9f')
            self.sheet(0,3.089,.046,w,.177,'#755d48' if part in (0,2,3,5) else '#536568',VENEER)
        if top>3.18:
            clear=top-3.18
            self.sheet(0,3.18+clear*.5,.043,w-.10,clear,'#d6cfb6')
            n=max(3,int(w/.907))
            for j in range(n):
                x=(j+.5-n/2)*(w-.12)/n
                self.sheet(x,3.18+clear*.5,.050,(w-.12)/n-.061,clear-.11,'#dbd5b9' if j%2 else '#d1c9b2')
                self.box(x,top-.062,.108,(w-.12)/n-.079,.043,.117,'#f4ddb8',LAMP)
            bottom=3.04 if upper else 2.27
            for side in (-1,1):self.box(side*(w/2-.058),(top+bottom)*.5,.093,.075,top-bottom,.138,'#8b765d',VENEER)
        signw=min(2.44,w*.67)
        if k%2==0 and not upper:
            self.box(0,mid,.104,signw+.081,.531,.085,'#6a5945')
            section(self,0,mid,.149,signw,.487,23+part)
        self.box(0,top,.106,w,.135,.172,'#877358',VENEER)
    def soffit(self,w,d,variation):
        # All y are relative to the sampled solid ceiling, all surfaces face down.
        if self.cat=='food':
            # A market nave in section: two bent timber wings meet at a high central seam.
            outline=[(-.50,-.69),(-.445,-.648),(-.343,-.465),(-.185,-.335),(0,-.286),(.185,-.335),(.343,-.465),(.445,-.648),(.50,-.69)]
            t=w/2
            for j,((a,y),(b,v)) in enumerate(zip(outline,outline[1:])):
                wood=['#beab8e','#c5b599','#cbbca1','#d6cbb5'][min(j,7-j)]
                self.face([(a*w,y,-d/2),(b*w,v,-d/2),(b*w,v,d/2),(a*w,y,d/2)],wood,VENEER)
            # The clerestory infill returns to a hanger on existing concrete, and light lines mark the aisles.
            for x in (-t,t):
                self.box(x,-.356,0,.067,.712,d,'#8c7b65',METAL)
                self.box(x*.916,-.684,0,.058,.036,d*.94,'#f5d7aa',LAMP)
            # Bent glulam ribs have a real section and form shadows on the fascia.
            for z in (-d*.365,d*.365):
                for (a,y),(b,v) in zip(outline[::2],outline[2::2]):
                    self.face([(a*w,y-.098,z+.042),(b*w,v-.098,z+.042),(b*w,v+.002,z+.042),(a*w,y+.002,z+.042)],'#987b5e',VENEER)
                    self.face([(a*w,y-.098,z-.042),(b*w,v-.098,z-.042),(b*w,v-.098,z+.042),(a*w,y-.098,z+.042)],'#997d64',VENEER)
        elif self.family in ('library','rail','room','riser','greenhouse','active'):
            # Low acoustic raft with chamfered perimeter and a continuous recessed luminous cove.
            w*=.79;d*=.775;r=min(w,d)*.15
            polygon=[(-w/2+r,-d/2),(w/2-r,-d/2),(w/2,-d/2+r),(w/2,d/2-r),(w/2-r,d/2),(-w/2+r,d/2),(-w/2,d/2-r),(-w/2,-d/2+r)]
            self.face([(x,-.416,z) for x,z in polygon],['#c4ad8e','#c6b898','#bfa58b'][variation%3],VENEER)
            for j,(x,z) in enumerate(polygon):
                b,v=polygon[(j+1)%len(polygon)]
                self.face([(x,-.416,z),(x,.003,z),(b,.003,v),(b,-.416,v)],self.trim,VENEER)
                self.face([(x*.965,-.421,z*.965),(b*.965,-.421,v*.965),(b*.920,-.421,v*.920),(x*.920,-.421,z*.920)],'#ead3aa',LAMP)
            for i in range(7):
                z=(i-3)*d*.087
                self.box(0,-.435,z,w*.65,.035,.022,'#967d61',VENEER)
        else:
            # Staggered service/light trays keep extraction and order lighting distinct.
            for j in range(2):
                ww=w*(.53 if j==0 else .245);dd=d*(.75 if j==0 else .605);x=w*(-.18 if j==0 else .267)
                y=.39+.12*j
                self.box(x,-y*.5,0,ww,y,dd,['#d0c2aa','#b6aa95'][j])
                self.box(x,-y-.013,0,ww*.82,.024,.063,'#ffe4ba' if self.family=='counter' else '#e9e9cc',LAMP)
                for q in (-1,1): self.box(x,-y-.006,q*dd*.29,ww*.66,.014,.090,'#827e70',METAL)

def placed(parts,x,y,z,yaw,origin):
    c,s=math.cos(yaw),math.sin(yaw)
    basis=np.array([(c,0,-s),(0,1,0),(s,0,c)])
    for mat,blob in parts.items():
        new=np.frombuffer(blob,DT).copy()
        new['p']=new['p']@basis+np.array((x,y,z))-origin
        new['n']=new['n']@basis
        yield mat,new.tobytes()

def bake(scratch,pilot=False):
    name='pilot' if pilot else 'all'
    walls=json.loads((scratch/'walls.json').read_text())
    plans={r['id']:r for r in data('source/v38/room-plan.json')}
    support=data('source/v38/support.json')
    tenants=data('authoring/v42/retail/sites.json')
    tiles=defaultdict(lambda:defaultdict(bytearray)); ledger={}; feature={}
    tile_size=36.
    def install(g,x,y,z,yaw):
        cell=(site['wing'],site['floor'],math.floor(x/tile_size),math.floor(z/tile_size))
        floor=plan['y'];origin=np.array([(cell[2]+.5)*tile_size,floor,(cell[3]+.5)*tile_size])
        for mat,arr in placed(g.data,x,y,z,yaw,origin):tiles[cell][mat].extend(arr)
    for site in tenants:
        tid=site['id'];cat=site['category'];plan=plans[tid]; seed=ident(tid);wlist=walls[tid];near=site['entry']
        if pilot and tid not in ['B1-AE1','BB1-MARKET','A1F-051','A1F-001','AB1-001','BRF-CAFE']:continue
        anchor=cat=='food' and site['area']>510
        high=anchor or tid=='A1F-051'
        counter=cat in ('cafe','restaurant')
        # A partition must face a shopper approaching from the real portal, except in a food anchor
        # where the sales circuit also follows solid lateral returns. Prefer rear/oblique bays.
        def facing(b):
            dx,dz=near[0]-b[0],near[1]-b[2]
            return (math.sin(b[3])*dx+math.cos(b[3])*dz)/max(.01,math.hypot(dx,dz))
        front=[b for b in wlist if facing(b)>.25]
        if not front and wlist:front=[max(wlist,key=facing)]
        wlist=wlist if high else front
        order=sorted(wlist,key=lambda b:(round(b[3],2),b[0],b[2]))
        if not high:
            order=[order[i] for i in linspace_indices(len(order),min(7,max(1,math.ceil(site['area']/125))))]
        ceilings=[(b,top) for b,top in zip(plan['ceiling'],support[tid]['ceiling']) if top is not None and 3.18<float(top)-plan['y']<7.5]
        if plan['floor']=='RF':ceilings=[]
        if not high:
            ceilings=[ceilings[i] for i in linspace_indices(len(ceilings),min(9,max(1,math.ceil(site['area']/95))))]
        for j,wall in enumerate(order):
            x,y,z,yaw,w,h,k=wall[:7]
            if h<2.94:continue
            section_id=5
            if cat=='food':
                # Hardware-sourced chilled or fresh labels are assigned below using actual station inventory.
                section_id=department(FOOD_ZONES.get(tid,[]),(x,z))
            g=Finish(cat)
            if len(wall)>7 and cat=='food':g.market_wall(w-.025,min(h,5.6),int(k)+seed,section_id,True)
            else:g.fascia(w-.025,min(h,5.6),int(k)+seed,site['wing'],section_id)
            install(g,x,y,z,yaw)
        for b,top in ceilings:
            x,z,yaw,w,d,v=b;g=Finish(cat);g.soffit(w*.986,d*.981,int(v)+seed%3);install(g,x,top,z,yaw)
        repl=bool(site['islands'] and cat in ('garden','book','cafe','restaurant') or site['wall_bays'] and cat in ('book','shoes') or tid=='BRF-CAFE')
        ledger[tid]={'wing':site['wing'],'floor':site['floor'],'category':cat,'sqm':site['area'],'surveyed_wall_bays':len(order),'supported_ceiling_bays':len(ceilings),'refitted_existing_fixture':repl,'full_visual_approval':False}
    folder=scratch/(name+'-rooms');folder.mkdir(exist_ok=True);out=[]
    for cell,parts in tiles.items():
        label='%s_%s_%d_%d'%cell
        row=next(x for x in plans.values()if x['wing']==cell[0]and x['floor']==cell[1])
        root=np.array([(cell[2]+.5)*tile_size,row['y'],(cell[3]+.5)*tile_size])
        write_mesh(folder/(label+'.bin'),parts)
        out.append([label,*root.tolist()])
    (scratch/(name+'-cells.json')).write_text(json.dumps(out))
    (scratch/(name+'-ledger.json')).write_text(json.dumps(ledger))
    print(name,len(ledger),'shops',len(out),'cells',sum(r['surveyed_wall_bays']for r in ledger.values()),'walls',sum(r['supported_ceiling_bays']for r in ledger.values()),'soffits',flush=True)

FOOD_ZONES={}
def load_food_zones():
    p=Path(__file__).with_name('food-zones.json')
    if p.exists():FOOD_ZONES.update(json.loads(p.read_text()))
if __name__=='__main__':
    load_food_zones()
    bake(Path(sys.argv[1]),'--pilot' in sys.argv[2:])
