"""Supported loose vegetables, Japanese paper jackets and stock for the older native sales kits."""
from collections import Counter
from pathlib import Path
import json,math,sys
import numpy as np
from interiors import Goods,Shop,ROOT,PAPER,BRASS,METAL,VENEER,MATT,DT,bound_book,section,write_mesh
GUIDE=['#45613b','#527846','#648246','#6d8848']
def stem(g,x,y,z,rx,rz,index):
    angle=index*2.4
    dx,dz=.017*math.cos(angle),.017*math.sin(angle)
    g.tube((x,y,z),(x+dx,y+.022,z+dz),.0035,'#594e2e',MATT)
    for a in range(3):
        t=angle+a*math.tau/3
        g.leaf(x,y+.002,z,.032*math.cos(t),.015,.032*math.sin(t),.008,GUIDE[(index+a)%4])

def tuber(g,x,y,z,length,width,angle,kind,idx):
    # Cross-sections run along the produce, giving carrots and aubergines different tapers.
    rings=((0,.22),(.08,.78),(.21,1),(.55,.72),(.82,.38),(.97,.12),(1,.03)) if kind=='carrot' else ((0,.18),(.09,.38),(.27,.61),(.50,.91),(.67,1),(.84,.85),(1,.25))
    cs,sn=math.cos(angle),math.sin(angle)
    shade=(['#ce783c','#df8b43','#db7133'] if kind=='carrot' else ['#583745','#493844','#693e55'])[idx%3]
    pts=[]
    for frac,r in rings:
        along=(frac-.5)*length; offset=.011*math.sin(math.pi*frac)
        cx=x+along*cs-offset*sn;cz=z+along*sn+offset*cs
        verts=[]
        for j in range(9):
            a=j*math.tau/9;ux=math.cos(a)*r*width
            verts.append((cx-sn*ux,y+width+.92*r*width*math.sin(a),cz+cs*ux))
        pts.append(verts)
    for row,nxt in zip(pts,pts[1:]):
        for j in range(9):
            k=(j+1)%9
            g.face([row[j],nxt[j],nxt[k],row[k]],shade)
    sx=x-length*.485*cs;sz=z-length*.485*sn
    for j in range(3):
        a=angle+.45*(j-1);dx=-.050*math.cos(a);dz=-.05*math.sin(a)
        g.leaf(sx,y+width,sz,dx,.019,dz,.007,GUIDE[j])
def cabbage(g,x,y,z,r,idx):
    # Overlapping cupped leaves with visible pale midribs.
    for layer in range(2):
        for j in range(6-layer):
            a=(j+.49*layer)*math.tau/(6-layer)+idx*.233
            dx,dz=math.cos(a),math.sin(a);ww=r*(.55-.10*layer);size=r*(1-.35*layer)
            pt=(x+size*.26*dx,y+.008+layer*.038,z+size*.26*dz)
            tip=(x+size*.91*dx,y+r*(1.13+.24*layer),z+size*.91*dz)
            mid=(x+size*1.06*dx,y+r*.70+layer*.035,z+size*1.06*dz)
            l=(mid[0]-dz*ww,y+r*(.94+.22*layer),mid[2]+dx*ww)
            rr=(mid[0]+dz*ww,y+r*(.94+.22*layer),mid[2]-dx*ww)
            shade=['#70905d','#87a373','#99ac75','#a6b67a','#748b54'][(idx+j+layer)%5]
            for p in [[pt,l,mid],[pt,mid,rr],[mid,l,tip],[mid,tip,rr]]:
                g.face(p,shade);g.face(p[::-1],shade)
            g.face([pt,(mid[0]-dz*.005,mid[1]+.001,mid[2]+dx*.005),tip,(mid[0]+dz*.005,mid[1]+.001,mid[2]-dx*.005)],'#bfd09a')
    g.profile(x,y+r*.60,z,[(0,r*.43),(.033,r*.41),(.049,r*.20)],'#b5c88d',(1,.86),8)
def pepper(g,x,y,z,r,idx):
    cs=['#c84936','#dc9b38','#7e9847','#ce7234'];rings=[]
    for lev,rad in [(0,.33),(.1,.80),(.34,.94),(.66,1),(.85,.86),(.94,.60),(.86,.24)]:
        pts=[]
        for j in range(18):
            a=j*math.tau/18+idx*.71;rr=r*rad*(.94+.12*math.cos(3*a+idx*.5))
            pts.append((x+rr*math.cos(a),y+lev*r*1.65,z+rr*math.sin(a)*.91))
        rings.append(pts)
    for p,q in zip(rings,rings[1:]):
        for j in range(len(p)):
            k=(j+1)%len(p);g.face([p[j],q[j],q[k],p[k]],cs[idx%4])
    stem(g,x,y+r*1.42,z,r,r,idx)
def vegetable(g,kind,x,y,z,idx,size):
    angle=.31*idx+.4*math.sin(idx*1.73)
    if kind=='cabbage':cabbage(g,x,y,z,size*.53,idx)
    elif kind=='pepper':pepper(g,x,y,z,size*.46,idx)
    else:tuber(g,x,y,z,size*1.54,size*(.18 if kind=='carrot' else .26),angle,kind,idx)
def packed_bed(g,x,y,z,w,d,kind,seed,divider=True):
    """Merchandise lies in formed timber bins, with a staggered second layer rather than a uniform grid."""
    if divider:
        g.box(x,y-.013,z,w,.026,d,'#9c8157',VENEER)
        for side in (-1,1):
            g.box(x+side*(w/2-.011),y+.033,z,.022,.087,d,'#b69c6c',VENEER)
            g.box(x,y+.025,z+side*(d/2-.010),w,.069,.022,'#b69c6c',VENEER)
    pitch=.145 if kind=='cabbage' else .098
    nx=max(2,int((w-.065)/pitch));nz=max(2,int((d-.048)/pitch))
    if kind in ('carrot','aubergine'):nx=max(2,int(w/.165));nz=max(2,int(d/.112))
    have=0
    for j in range(nz):
        for i in range(nx):
            k=i+j*nx+seed
            xx=x+((i+.5)/nx-.5)*(w-.068)+.007*math.sin(3.75*k)
            zz=z+((j+.5)/nz-.5)*(d-.052)+.005*math.cos(4.7*k)
            vegetable(g,kind,xx,y+.003,zz,k%31,pitch*(.90+.14*math.sin(k*1.3)))
            have+=1
    return have
def central_harvest(self):
    # Three zones read differently from a standing customer: leaves, roots and nightshades.
    base=self.shell(.545)
    for side in (-1,1):
        self.tube((side*1.19,base,-.418),(side*1.19,1.81,-.418),.023,BRASS)
        self.tube((side*1.19,1.68,-.418),(side*1.19,1.828,.30),.013,BRASS)
    for k in range(11):
        x=-1.27+k*(2.54/11);w=2.54/11;colour=['#d6c095','#657b6a'][k%2]
        path=[(-.46,1.815),(-.31,1.873),(-.10,1.90),(.12,1.895),(.32,1.848)]
        for (z,y),(zz,b) in zip(path,path[1:]):
            face=[(x,y,z),(x+w,y,z),(x+w,b,zz),(x,b,zz)]
            self.face(face,colour,9);self.face(face[::-1],colour,9)
        self.silhouette([(x,1.848),(x+w,1.848),(x+w,1.791),(x+w*.74,1.775),(x+w*.42,1.771),(x,1.789)],(.318,.010),colour)
    for row in range(2):
        for i in range(3):
            x=(i-1)*.832;z=.211-row*.431;top=base+.045+row*.142
            self.slab(x,top-.012,z,.81,.409,top-base-.012,self.trim,VENEER)
            kind=[['carrot','cabbage','pepper'],['aubergine','pepper','carrot']][row][i]
            packed_bed(self,x,top,z,.793,.395,kind,i+row*5)
            self.farm_ticket(x+.235,top+.046,z+.181,i+row*3)
    self.plate(0,1.41,-.390,.65,.395)
    self.tube((0,1.35,-.422),(0,1.81,-.422),.014,BRASS)

def top_candidates(faces,x,z):
    ys=[]
    for x0,z0,x1,z1,x2,z2,y in faces:
        dx1=x1-x0;dz1=z1-z0;dx2=x2-x0;dz2=z2-z0
        det=dx1*dz2-dx2*dz1
        if abs(det)<1e-8:continue
        a=((x-x0)*dz2-(z-z0)*dx2)/det;b=(dx1*(z-z0)-dz1*(x-x0))/det
        if a>=-.001 and b>=-.001 and a+b<=1.001:ys.append(y)
    return ys
def local_top(faces,x,z,desired):
    hits=top_candidates(faces,x,z)
    return min(hits,key=lambda h:abs(h-desired)) if hits else None
def double_shelf(g,edition,faces):
    count=0
    for side in [1,-1]:
        book=Goods('book',edition%3)
        for level,y in enumerate((.14,.52,.90)):
            for bay in range(8):
                x=(bay-3.5)*.204
                if local_top(faces,x,.19,y) is None:raise ValueError('book without shelf')
                idx=(bay*5+level*7+edition+9*(side<0))%32
                if (bay+level+edition)%3==0:
                    for j in range(5):
                        bound_book(book,x+(j-2)*.032,y+.001,.198,.132,.224+.017*((j+bay)%3),.029,idx+j,'spine')
                    count+=5
                else:
                    bound_book(book,x,y+.001,.205,.157+.015*(bay%2),.232+.018*((bay+level)%4),.026,idx)
                    count+=1
        for mat,buffer in book.data.items():
            arr=np.frombuffer(buffer,DT).copy()
            if side<0:
                arr['p'][:,[0,2]]*=-1;arr['n'][:,[0,2]]*=-1
            g.data[mat].extend(arr.tobytes())
    return count

def make(scratch):
    survey=scratch/'shop-kits.json'
    if not survey.exists():survey=Path(__file__).with_name('v43-stock-surfaces.json')
    source=json.loads(Path(__file__).with_name("v43-stock-surfaces.json").read_text())
    source.update(json.loads(survey.read_text()))
    output=scratch/'native-stock';output.mkdir(exist_ok=True)
    report={}
    for name,info in source.items():
        if not info['faces']:continue
        num=int(name.split('-')[1]);g=Goods('book' if info['kind']=='book' else 'food',num%3)
        placements=0;faces=info['faces'];levels=[]
        if info['kind']=='book':placements=double_shelf(g,num,faces)
        else:
            w=.452 if info['kind']=='crates' else .541
            xs=[-.746,-.250,.248,.743] if info['kind']=='crates' else [-.56,0,.56]
            target=.53 if info['kind']=='crates' else .94
            for j,x in enumerate(xs):
                y=local_top(faces,x,0,target)
                if y is None:raise ValueError((name,x,'missing support'))
                levels.append(y)
                placements+=packed_bed(g,x,y+.014,0,w,.55 if info['kind']=='crates' else .51,['cabbage','carrot','pepper','aubergine'][(j+num)%4],j*5+num,True)
        write_mesh(output/(name+'.bin'),g.data)
        report[name]={'kind':info['kind'],'kept_materials':[info['materials'][i]for i in info['keep']],'sales_units':placements,'tops_m':levels}
    (scratch/'stock-build.json').write_text(json.dumps(report,ensure_ascii=False))
if __name__=='__main__':make(Path(sys.argv[1]))
