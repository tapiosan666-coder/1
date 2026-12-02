"""Rebuild the original Comet Market visitor on the shipped FY-F-01 rig.

Run from any directory with Python 3, NumPy, SciPy and Pillow. Bake Godot materials
after import using authoring/v41/character/bake.gd. Model units are metres.
"""
from collections import defaultdict
from pathlib import Path
import math
import os
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.spatial import cKDTree
from mesh_io import RigModel
from portrait_paint import bake_projection, face, iris

ROOT=Path(__file__).resolve().parents[3]
SOURCE=ROOT/'assets/v20/character/FY-F-01.glb'
OUTPUT=ROOT/'assets/v41/people/shoppers'
OUTPUT.mkdir(parents=True,exist_ok=True)
rig=RigModel(SOURCE)
g=rig.scene
original=list(rig.primitives())
parts={n:p for n,p in original}
def data(p,k):return rig.array(p['attributes'][k])
def coords(name):return data(parts[name],'POSITION')
for img in g['images']:
    img['uri']=Path(os.path.relpath((SOURCE.parent/img['uri']).resolve(),OUTPUT)).as_posix()
for name,p in original:
    tag=g['materials'][p['material']]['name']
    if tag in ('Face_00_SKIN','EyeIris_00_EYE'):
        image=g['images'][4 if tag=='Face_00_SKIN' else 3]
        path='complexion.png' if tag=='Face_00_SKIN' else 'hazel.png'
        bake_projection(rig,p,OUTPUT/image['uri'],OUTPUT/path,face if tag=='Face_00_SKIN' else iris,1024 if tag=='Face_00_SKIN' else 768)
        image['uri']=path

def bell(x,center,width):return np.exp(-((x-center)/width)**2)
# Softer jaw corners, lifted cheekbone plane, slight profile break at the nasal bridge.
# The eye sockets and perioral loops are held still for all 57 facial morphs.
for name,p in original:
    if g['materials'][p['material']]['name']!='Face_00_SKIN':continue
    a=data(p,'POSITION'); x,y,z=a.T.copy(); front=np.clip((z+.004)/.046,0,1)
    a[:,0]+=np.sign(x)*(-.0028*bell(y,1.411,.019)*bell(abs(x),.062,.03)+.0019*bell(y,1.450,.014)*bell(abs(x),.06,.022))*front
    a[:,2]+=.0024*bell(y,1.439,.009)*bell(x,0,.009)*front
    a[:,2]+=.0032*bell(y,1.447,.015)*bell(abs(x),.047,.023)*front
    a[:,1]+=.0014*bell(y,1.379,.008)*bell(x,0,.042)
    p['attributes']['POSITION']=rig.append(a,bounds=True)

# Tune the cut of the cape-like original sleeves and the straight trousers before
# fitting the custom lapels/seams. This preserves existing artist-authored weights.
for name in ('ShortOpenCardigan','TailoredWideTrousers'):
    p=parts[name]; a=data(p,'POSITION'); x,y,z=a.T.copy()
    if name=='ShortOpenCardigan':
        d=np.clip((abs(x)-.145)/.15,0,1)
        a[:,1]-=.012*d*(.65+.35*bell(y,1.26,.095))
        a[:,2]*=1-.15*d
        # Turn the cropped side hem up into the waist, a softer overshirt profile.
        a[:,1]+=.009*bell(y,1.03,.024)*np.clip(abs(x)/.14,0,1)
    else:
        crease=bell(abs(x),.085,.024)*bell(y,.59,.32)
        a[:,2]+=.009*crease*np.clip(z/.055,0,1)
        a[:,0]+=.006*np.sign(x)*bell(abs(x),.155,.035)*bell(y,.4,.22)
    p['attributes']['POSITION']=rig.append(a,bounds=True)

def unit(a):
    a=np.asarray(a,dtype=float);return a/max(np.linalg.norm(a),1e-10)

class Shell:
    def __init__(self):
        self.pos=defaultdict(list);self.uv=defaultdict(list);self.indices=defaultdict(list);self.bind=defaultdict(list)
    def patch(self,mat,xyz,bind='body',reverse=False):
        xyz=np.asarray(xyz);ny,nx=xyz.shape[:2];start=len(self.pos[mat])
        self.pos[mat].extend(xyz.reshape(-1,3));self.bind[mat].extend([bind]*nx*ny)
        self.uv[mat].extend([[x/(nx-1),y/(ny-1)] for y in range(ny) for x in range(nx)])
        for y in range(ny-1):
            for x in range(nx-1):
                i=start+y*nx+x
                idx=[i,i+1,i+nx,i+1,i+nx+1,i+nx]
                if reverse:idx=[idx[k] for k in [0,2,1,3,5,4]]
                self.indices[mat].extend(idx)
    def sweep(self,mat,path,width,height,axis=(1,0,0),bind='body',sides=9):
        path=np.asarray(path);rings=[]
        for i,c in enumerate(path):
            tangent=unit(path[min(i+1,len(path)-1)]-path[max(0,i-1)])
            right=unit(np.asarray(axis)-tangent*np.dot(tangent,axis))
            if np.linalg.norm(right)<.5:right=unit(np.cross(tangent,[0,0,1]))
            up=unit(np.cross(tangent,right))
            angles=np.linspace(0,2*np.pi,sides+1)
            w=width[i] if np.ndim(width) else width
            h=height[i] if np.ndim(height) else height
            rings.append([c+right*w*math.cos(t)+up*h*math.sin(t) for t in angles])
        self.patch(mat,rings,bind)
    def curve(self,mat,anchors,width,height=None,axis=(1,0,0),bind='body',sides=9,sections=20):
        keys=np.linspace(0,1,len(anchors));t=np.linspace(0,1,sections)
        path=PchipInterpolator(keys,anchors)(t)
        w=np.interp(t,keys,width) if np.ndim(width) else width
        h=np.interp(t,keys,height) if np.ndim(height) else (width if height is None else height)
        self.sweep(mat,path,w,h,axis,bind,sides)
shell=Shell()

# Project every tailored detail onto the rest-pose exterior. Curved panels follow
# the actual garment instead of floating in front of a plane.
class Exterior:
    def __init__(self,names):
        self.tris=[]
        for name in names:
            p=parts[name];a=data(p,'POSITION');ix=rig.array(p['indices']).reshape(-1,3)
            self.tris.extend(a[ix])
        t=np.array(self.tris);self.a=t[:,0];self.b=t[:,1]-self.a;self.c=t[:,2]-self.a
        det=self.b[:,0]*self.c[:,1]-self.b[:,1]*self.c[:,0]
        self.det=np.where(abs(det)<1e-11,np.nan,det)
        vv=t.reshape(-1,3);self.tree=cKDTree(vv[:,:2]);self.vv=vv
    def at(self,x,y,front=True):
        dx=x-self.a[:,0];dy=y-self.a[:,1]
        u=(dx*self.c[:,1]-dy*self.c[:,0])/self.det
        v=(dy*self.b[:,0]-dx*self.b[:,1])/self.det
        ok=(u>=-.0005)&(v>=-.0005)&(u+v<=1.0005)
        z=(self.a[:,2]+u*self.b[:,2]+v*self.c[:,2])[ok]
        if not len(z):z=self.vv[self.tree.query([x,y],k=10)[1],2]
        return float(np.max(z) if front else np.min(z))
torso=Exterior(['ShortOpenCardigan','TuckedIvoryKnit','AnatomicalBodyAndHands'])
def frontpanel(mat,rows,offset=.004,bind='body',fold=.002,reverse=True):
    # rows are (y,left edge,right edge), ordered top to hem.
    panel=[]
    for y,x1,x2 in rows:
        xs=np.linspace(x1,x2,8)
        panel.append([[x,y,torso.at(x,y)+offset+fold*np.sin(np.pi*k/7)]for k,x in enumerate(xs)])
    shell.patch(mat,panel,bind,reverse)
    return np.array(panel)
# Jacket collar and lapels are inlaid saffron twill, lifting away at the notches.
for s in (-1,1):
    lap=frontpanel('HoneyTwill',[(1.361,s*.047,s*.099),(1.348,s*.039,s*.106),(1.324,s*.035,s*.094),(1.312,s*.037,s*.076),(1.295,s*.039,s*.086),(1.27,s*.044,s*.074),(1.229,s*.054,s*.062)],.007)
    shell.sweep('CocoaLeather',lap[:,-1]+[0,0,.0007],.00135,.00105,axis=(0,0,1),sides=6)
    shell.sweep('Topstitch',lap[:,1]+[0,0,.0014],.0007,.0007,axis=(0,0,1),sides=5)
    # Turned pockets, their centre darts and a real stitched rim.
    pocket=frontpanel('RussetPocket',[(1.166,s*.071,s*.124),(1.151,s*.068,s*.129),(1.125,s*.071,s*.128),(1.109,s*.081,s*.117)],.005)
    shell.sweep('Topstitch',pocket[-1]+[0,0,.001],.00065,.00065,axis=(0,0,1),sides=5)
    shell.sweep('HoneyTwill',pocket[0]+[0,0,.002],.0037,.0031,axis=(0,1,0),sides=7)
    # Collar also continues into the shoulder and nape.
    line=[]
    for angle in np.linspace(0,1,22):
        x=s*(.052+.065*angle);y=1.363-.019*angle
        line.append([x,y,torso.at(x,y,False)-.004])
    shell.sweep('HoneyTwill',line,.010,.004,axis=(0,1,0))
# Folded silk neckerchief including the rear fold, asymmetric knot and hem stripe.
theta=np.linspace(0,math.tau,75);scarf=[]
for row in np.linspace(0,1,6):
    r=.039+.007*row;scarf.append([[(r+.001)*math.sin(a),1.378-.020*row-.004*math.cos(a)**3,-.025+(r+.007)*math.cos(a)]for a in theta])
shell.patch('PetrolSilk',scarf,'body')
shell.sweep('Champagne',np.array(scarf[-1]),.0014,.0010,axis=(0,1,0),bind='body',sides=6)
tail=frontpanel('PetrolSilk',[(1.354,.007,.030),(1.336,.005,.023),(1.315,-.001,.025),(1.298,-.016,.017),(1.276,-.014,-.007)],.010,'body',.006)
for line in [tail[:,1],tail[:,-2]]:
    shell.sweep('Champagne',line+[0,0,.001],.0011,.0009,axis=(0,0,1),sides=5)
kn=frontpanel('PetrolSilk',[(1.362,.001,.020),(1.349,.002,.027),(1.339,.007,.020)],.014,'body',.005)
# Contoured belt and small keepers at high waist; the buckle sits on the garment.
pants=Exterior(['TailoredWideTrousers','TuckedIvoryKnit'])
belt=[]
for h in np.linspace(0,1,4):
    ring=[]
    for a in theta:
        x=.133*math.sin(a);y=1.018-.015*h-.004*np.cos(a)**2
        ring.append([x,y,pants.at(x,y,math.cos(a)>0)+.002*np.sign(math.cos(a))])
    belt.append(ring)
shell.patch('CocoaLeather',belt,'hips')
def rounded_rect(cx,cy,w,h,r,z):
    ar=[]
    for bx,by,start in [(w/2-r,h/2-r,0),(-w/2+r,h/2-r,90),(-w/2+r,-h/2+r,180),(w/2-r,-h/2+r,270)]:
        for d in np.linspace(start,start+90,6):
            ar.append([cx+bx+r*math.cos(math.radians(d)),cy+by+r*math.sin(math.radians(d)),z])
    return np.array(ar+[ar[0]])
shell.sweep('Brass',rounded_rect(0,1.007,.031,.020,.005,pants.at(0,1.015)+.006),.0024,.0016,axis=(0,0,1),bind='hips',sides=7)
# Slim cross-body strap has sewn edges, a shoulder turn and a rear run.
def band_path(front):
    rows=[]
    sign=1 if front else -1
    for t in np.linspace(0,1,35):
        x=.100-.222*t;y=1.353-.305*t
        xs=np.linspace(x-.009,x+.009,5)
        rows.append([[xx,y,torso.at(xx,y,front)+sign*(.010+.0015*math.sin(j*math.pi/4))] for j,xx in enumerate(xs)])
    root=np.copy(rows[-1])
    end=np.array([-.180 if front else -.164,1.018,.155 if front else .060])
    mid=np.array([-.153 if front else -.155,1.033,.119 if front else -.027])
    start=np.mean(root,axis=0)
    # Go over the side of the garment before ending at each bag ring.
    for t in np.linspace(.1,1,10):
        pos=(1-t)**2*start+2*(1-t)*t*mid+t*t*end
        rows.append([pos+np.array([(1-t)*.009*u,0,-.009*t*u]) for u in np.linspace(-1,1,5)])
    shell.patch('CocoaLeather',rows,reverse=not front)
    if front:
        for side in [0,4]:
            shell.sweep('CopperBinding',np.array(rows)[:,side]+[0,0,.0008],.0009,.0009,axis=(0,0,1),sides=5)
    return np.asarray(rows[0])
frontstrap=band_path(True); rearstrap=band_path(False)
shoulder=[]
for t in np.linspace(0,1,14):
    row=frontstrap*(1-t)+rearstrap*t
    row[:,1]+=.020*np.sin(t*np.pi)
    shoulder.append(row)
shell.patch('CocoaLeather',shoulder)
# Saddle bag: continuous rounded gusset with a raised, folded flap, clasp, stitch
# line and two anchors. All parts share the same pelvis transform while walking.
bag_starts={material:len(verts) for material,verts in shell.pos.items()}
bx,by,bz=-.102,.963,.124;outline=rounded_rect(bx,by,.147,.113,.026,bz)
rings=[]
for s,z in [(.90,bz-.016),(.99,bz-.010),(1,bz+.017),(.97,bz+.026),(.83,bz+.033),(.02,bz+.035)]:
    r=outline.copy();r[:,0]=bx+(r[:,0]-bx)*s;r[:,1]=by+(r[:,1]-by)*s;r[:,2]=z;rings.append(r)
shell.patch('SaddleSuede',rings,'hips')
flap=[]
for t in np.linspace(0,1,11):
    xs=np.linspace(-1.,1.,22); flap.append([[bx+.069*u,by+.052-.062*t+.014*t*abs(u)**2,bz+.028+.009*np.sin(t*2)+.007*(1-u*u)] for u in xs])
shell.patch('CocoaLeather',flap,'hips',True)
shell.sweep('Topstitch',np.array(flap[-1])+[0,0,.001],.00115,.001,axis=(0,0,1),bind='hips',sides=7)
shell.sweep('Brass',rounded_rect(bx,by-.002,.020,.015,.004,bz+.046),.0024,.0017,axis=(0,0,1),bind='hips')
for sign in (-1,1):
    shell.sweep('Brass',rounded_rect(bx+.057*sign,by+.053,.020,.024,.006,bz+.015),.0024,.0018,axis=(0,0,1),bind='hips')
# Swing clearance. With a hip bag the knee passes in front of the shell on a
# bench instead of through it. The two rings meet the front and rear strap.
turn=math.radians(-67)
rotation=np.array([[math.cos(turn),0,math.sin(turn)],[0,1,0],[-math.sin(turn),0,math.cos(turn)]])
for mat,verts in shell.pos.items():
    start=bag_starts.get(mat,0)
    if len(verts)>start:
        old=np.array(verts[start:])
        shell.pos[mat][start:]=((old-[bx,by,bz])@rotation.T+[-.173,.963,.110]).tolist()
p=parts['Hair'];a=data(p,'POSITION');x,y,z=a.T.copy()
lower=np.clip((1.51-y)/.17,0,1)
a[:,0]*=1-.26*lower
a[:,1]+=.042*lower**1.2+.010*lower*np.clip(-x/.12,0,1)
a[:,2]+=.026*lower*np.clip((-z-.02)/.13,0,1)
p['attributes']['POSITION']=rig.append(a,bounds=True)
hair=Exterior(['Hair','ShortHairScalp'])
# A swept chignon: six broad, interlocked swathes wrap the same mass. Their
# irregular seam spirals give the updo a directional silhouette at all angles.
for lock in range(8):
    grid=[]
    for t in np.linspace(.012,.994,29):
        a=math.pi*t
        section=[]
        for u in np.linspace(-1,1,9):
            ph=math.tau*lock/8 +.99*t+u*.414
            radius=math.sin(a)*(.95+.05*math.cos(u*math.pi))
            section.append([.030+.066*radius*math.cos(ph),1.573+.077*math.cos(a)+.034*radius*math.sin(ph),-.124+.068*radius*math.sin(ph)-.010*math.cos(a)])
        grid.append(section)
    shell.patch('TwistedHair' if lock%3 else 'SunlitLock',grid,'head',True)
    # Narrow secondary engraved strand on the larger swath. Recessed between
    # highlights, rather than a uniform striped bun.
    line=np.array(grid)[3:-3,5];t=np.linspace(0,1,len(line))
    shell.sweep('HairRidge',line,.0004+.0011*np.sin(t*np.pi),.0004+.0011*np.sin(t*np.pi),axis=(0,0,1),bind='head',sides=6)
# Front new lock contours are fitted to the reshaped existing fringe for most of
# their length, then taper to free tips. The temple remains clear of the eyes.
for sign in (-1,1):
    anchors=[(.073*sign,1.563,.059),(.091*sign,1.527,.063),(.096*sign,1.493,.043),(.091*sign,1.459,.043),(.099*sign,1.424,.053),(.114*sign,1.416,.047)]
    shell.curve('TwistedHair',anchors,[.005,.012,.011,.008,.005,.0003],[.003,.006,.006,.005,.003,.0002],bind='head',sections=28,sides=10)
# An asymmetric enamel barrette: curved setting, three glazed leaves pressed in
# relief and a wire spine. All are fitted above the left temple.
pts=[]
for t in np.linspace(0,1,23):
    x=-.074-.021*t; y=1.555-.026*t
    pts.append([x,y,hair.at(x,y)+.007])
shell.sweep('Brass',pts,.0023,.0017,bind='head',sides=8)
for u in [.21,.52,.81]:
    c=np.array(pts[int(u*(len(pts)-1))]);panel=[]
    for j in np.linspace(0,1,9):
        w=.0035*math.sin(math.pi*j)
        panel.append([c+[.007*j+k*w,.009*j-k*w,.001+.002*np.sin(math.pi*j)*(1-abs(k))]for k in [-1,0,1]])
    shell.patch('GreenEnamel',panel,'head')
    shell.sweep('Champagne',np.array(panel)[:,1]+[0,0,.0003],.00037,.00045,bind='head',sides=5)
# Sculpted cuff seam and subtle back yoke, with an inverted pleat.
back=[]
for x in np.linspace(-.12,.12,28):
    y=1.292-.014*(1-abs(x)/.12)
    back.append([x,y,torso.at(x,y,False)-.003])
shell.sweep('CopperBinding',back,.0016,.0012,axis=(0,1,0),sides=7)
for s in (-1,1):
    line=[]
    for t in np.linspace(0,1,23):
        y=1.278-.228*t;x=s*(.001+.010*math.sin(t*math.pi))
        line.append([x,y,torso.at(x,y,False)-.0025-.005*math.sin(t*math.pi)])
    shell.sweep('RussetPocket',line,.0035,.0014,axis=(1,0,0),sides=7)

# Slant-entry pockets and tailoring seams follow the continuous leg, with
# softer folds at knee and ankle. Bind to the trousers for sit/stand poses.
for side in (-1,1):
    for line,mat,diameter in [([(.092,.987),(.108,.967),(.130,.947),(.146,.918)],'DenimWelt',.0027),
                              ([(.093,.982),(.109,.964),(.132,.943),(.148,.916)],'DenimSeam',.0009)]:
        points=[[side*x,y,pants.at(side*x,y)+.0015] for x,y in line]
        shell.curve(mat,points,diameter,diameter*.75,axis=(1,0,0),bind='trousers',sections=15,sides=6)
    # The line travels down the side/front quarter and ends in a turned cuff.
    points=[]
    for y in np.linspace(.91,.131,36):
        x=side*(.130-.011*math.sin(y*math.pi))
        points.append([x,y,pants.at(x,y)+.0015])
    shell.sweep('DenimSeam',points,.0008,.00055,bind='trousers',sides=6)
    for y in [.126,.132]:
        points=[]
        for x in np.linspace(.039,.134,27):
            xx=x*side; yy=y+.002*math.cos((x-.085)*24)
            points.append([xx,yy,pants.at(xx,yy)+.0014])
        shell.sweep('DenimWelt',points,.0018,.0012,axis=(0,1,0),bind='trousers',sides=6)
# New cross-lacing tracks the real curved trainer upper at each foot. Preserve
# the original toe box, outsole and the rigged transition to the ankle.
shoe=parts['CasualSneakers'];shoe_pos=data(shoe,'POSITION');shoetr=shoe_pos[rig.array(shoe['indices']).reshape(-1,3)]
pa=shoetr[:,0];pb=shoetr[:,1]-pa;pc=shoetr[:,2]-pa
det=pb[:,0]*pc[:,2]-pb[:,2]*pc[:,0];det=np.where(abs(det)<1e-10,np.nan,det)
def shoe_top(x,z):
    dx=x-pa[:,0];dz=z-pa[:,2]
    u=(dx*pc[:,2]-dz*pc[:,0])/det;v=(dz*pb[:,0]-dx*pb[:,2])/det
    use=(u>=0)&(v>=0)&(u+v<=1.)
    return max((pa[:,1]+pb[:,1]*u+pc[:,1]*v)[use],default=.045)
for side in (-1,1):
    bind='leftFoot' if side>0 else 'rightFoot'
    for row,z in enumerate([.013,.032,.051]):
        for cross in [-1,1]:
            path=[]
            for f in np.linspace(0,1,9):
                x=side*(.084+cross*.016*(2*f-1))
                zz=z+.008*f;yy=shoe_top(x,zz)+.0026+.0018*np.sin(f*np.pi)
                path.append([x,yy,zz])
            shell.sweep('Champagne',path,.0011,.0008,axis=(0,1,0),bind=bind,sides=6)

# Native skin weights are transferred from nearby body vertices, while rigid
# accessories bind explicitly to head/hips. No pose, morph or animation is baked.
body=parts['AnatomicalBodyAndHands']
cloth=[parts[n] for n in ['ShortOpenCardigan','TuckedIvoryKnit','AnatomicalBodyAndHands']]
bp=np.concatenate([data(p,'POSITION') for p in cloth]);tree=cKDTree(bp)
bj=np.concatenate([data(p,'JOINTS_0') for p in cloth])
# The original exporter can use either float or normalised byte weights.
bw=np.concatenate([data(p,'WEIGHTS_0')/max(data(p,'WEIGHTS_0').max(),1.) for p in cloth])
# Remove totally concealed underlayers to prevent them cutting through the
# jacket when the old rest-pose sleeves relax down to a shopper's sides.
for name in ('AnatomicalBodyAndHands','TuckedIvoryKnit'):
    part=parts[name];vertices=data(part,'POSITION');ix=rig.array(part['indices']).reshape(-1,3)
    cx,cy,cz=vertices[ix].mean(axis=1).T
    if name=='AnatomicalBodyAndHands':
        hide=(abs(cx)<.296)&(cy>1.012)&(cy<1.386)&((abs(cx)>.064)|(cy<1.327))
    else:
        hide=(cy>1.037)&((cz<-.006)|(abs(cx)>.074))
    part['indices']=rig.append(ix[~hide].ravel(),5123)
if bw.max()>1.01:bw=bw/bw.max()
pants_part=parts['TailoredWideTrousers'];pants_tree=cKDTree(data(pants_part,'POSITION'))
pants_bones=data(pants_part,'JOINTS_0');pants_weights=data(pants_part,'WEIGHTS_0')
colors={'DenimSeam':'637488','DenimWelt':'435366','HoneyTwill':'cb8c54','CocoaLeather':'563a33','Topstitch':'e0b58a','RussetPocket':'b0694a',
        'PetrolSilk':'276167','Champagne':'e7cfa0','Brass':'c69b5a','CopperBinding':'9c6448',
        'HairRidge':'61444b','SaddleSuede':'b77b52','TwistedHair':'65424b','SunlitLock':'794e54','GreenEnamel':'31857e'}
new_parts=[]
for mat,vertices in shell.pos.items():
    pos=np.array(vertices);ix=np.array(shell.indices[mat]).reshape(-1,3)
    normal=np.zeros_like(pos)
    norms=np.cross(pos[ix[:,1]]-pos[ix[:,0]],pos[ix[:,2]]-pos[ix[:,0]])
    for corner in range(3):np.add.at(normal,ix[:,corner],norms)
    normal/=np.maximum(1e-12,np.linalg.norm(normal,axis=1)[:,None])
    # The two-sided surface shader flips a back-facing normal on sheet details.
    ids=np.zeros((len(pos),4),np.uint16);ws=np.zeros((len(pos),4))
    near=tree.query(pos,k=1)[1]
    for i,bind in enumerate(shell.bind[mat]):
        if bind=='body':
            ids[i]=bj[near[i]];ws[i]=bw[near[i]]/max(bw[near[i]].sum(),1.e-8)
        elif bind=='trousers':
            k=pants_tree.query(pos[i])[1];ids[i]=pants_bones[k];ws[i]=pants_weights[k]/max(pants_weights[k].sum(),1e-8)
        else:
            ids[i,0]=rig.joints.index(bind);ws[i,0]=1
    rgb=tuple(bytes.fromhex(colors[mat]))
    factor=[((c/255+.055)/1.055)**2.4 for c in rgb]+[1]
    mi=len(g['materials']);g['materials'].append({'name':'Atelier_'+mat,'doubleSided':True,
        'pbrMetallicRoughness':{'baseColorFactor':factor,'metallicFactor':.45 if mat=='Brass' else 0,'roughnessFactor':.58}})
    new_parts.append({'attributes':{'POSITION':rig.append(pos,bounds=True),'NORMAL':rig.append(normal),
        'TEXCOORD_0':rig.append(shell.uv[mat]),'JOINTS_0':rig.append(ids,5123),'WEIGHTS_0':rig.append(ws)},
        'indices':rig.append(ix.ravel(),5123),'material':mi})
mesh=len(g['meshes']);g['meshes'].append({'name':'Atelier tailoring and coiffure','primitives':new_parts})
node=len(g['nodes']);g['nodes'].append({'name':'AtelierTailoring','mesh':mesh,'skin':0})
g['nodes'][g['scenes'][0]['nodes'][0]]['children'].append(node)
rig.save(OUTPUT/'Atelier.glb')
print('New skinned garment and coiffure',sum(len(v)//3 for v in shell.indices.values()),'triangles')
