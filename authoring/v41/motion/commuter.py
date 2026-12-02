"""Build the city commuter for the GPU hunt rig. Run through bake_commuter.gd.
Metres, +Y up, -Z forward. Encoded UV channels retain the shipping rig and player identity."""
from pathlib import Path
import math, struct, sys
import numpy as np
from scipy.interpolate import PchipInterpolator

work=Path(sys.argv[1])
def unpack(path):
    with open(path,'rb') as f:
        return [np.frombuffer(f.read(struct.unpack('<I',f.read(4))[0]),dtype='<i4' if i==5 else '<f4').reshape(-1,k) for i,k in enumerate((3,3,4,2,2,3))]
v0,n0,c0,b0,m0,t0=unpack(work/'source.bin')
verts=[]; norms=[]; colors=[]; bones=[]; masks=[]; faces=[]
pi=math.pi; tau=math.tau
def color(hexcode,mask=0):
    return [int(hexcode[i:i+2],16)/255 for i in (0,2,4)]+[mask]
def grid(rows,material,bone,part,out,wrap=False,tones=None):
    p=np.asarray(rows,float); nr,nc,_=p.shape
    tr=[]
    for j in range(nr-1):
        for i in range(nc if wrap else nc-1):
            h=(i+1)%nc;a=j*nc+i;b=j*nc+h;c=(j+1)*nc+i;d=(j+1)*nc+h
            tr.extend(((a,b,c),(b,d,c)))
    p=p.reshape(-1,3);tr=np.asarray(tr,dtype=int)
    dest=np.asarray(out(p[tr].mean(axis=1)) if callable(out) else out)
    ns=np.cross(p[tr[:,1]]-p[tr[:,0]],p[tr[:,2]]-p[tr[:,0]])
    inside=(ns*dest).sum(axis=1)<0;tr[inside]=tr[inside][:,[0,2,1]];ns[inside]*=-1
    vn=np.zeros_like(p)
    for i in range(3):np.add.at(vn,tr[:,i],ns)
    vn/=np.maximum(np.linalg.norm(vn,axis=1,keepdims=True),1e-12)
    idx=len(verts);verts.extend(p);norms.extend(vn);colors.extend(tones if tones is not None else [material]*len(p))
    bones.extend([[bone,bone]]*len(p));masks.extend([[0,part]]*len(p));faces.extend(tr[:,::-1]+idx)
def ellipse_profile(profile,material,bone,part=0,segments=44,centre=(0,0),shape=None):
    rows=[]
    for y,rx,front,back in profile:
        row=[]
        for a in np.arange(segments)*tau/segments:
            s,c=np.sin(a),np.cos(a)
            p=[centre[0]+rx*s,y,centre[1]-c*(front if c>=0 else back)]
            row.append(shape(p,a) if shape else p)
        rows.append(row)
    def radial(p):return np.stack((p[:,0]-centre[0],.06*(p[:,1]-np.mean(p[:,1])),p[:,2]-centre[1]),axis=1)
    grid(rows,material,bone,part,radial,True)
def faceplate(fn,mat,bone=9,part=0,size=(17,5)):
    cols,rows=size
    grid([[fn(u,v) for u in np.linspace(0,1,cols)] for v in np.linspace(0,1,rows)],mat,bone,part,[0,0,-1])
def smooth(x):x=np.clip(x,0,1);return x*x*(3-2*x)
def gaussian(x,y,cx,cy,wx,wy):
    return np.exp(-((x-cx)/wx)**2-((y-cy)/wy)**2)
skin=color('d8aa8b')
ink=color('3a272f')
# A consistent continuous face in profile. Small upper lip, nose wings, cheeks and
# brow bridge are sculpted in the same surface as the jaw; there is no inset eye cavity.
profile=np.asarray([[1.478,.050,.043,.050],[1.518,.054,.046,.052],[1.550,.052,.052,.056],[1.569,.044,.067,.059],[1.579,.040,.084,.063],[1.590,.053,.094,.071],[1.611,.070,.101,.082],[1.637,.081,.100,.088],[1.664,.093,.097,.097],[1.697,.098,.098,.104],[1.732,.100,.104,.108],[1.765,.098,.103,.104],[1.804,.093,.093,.098],[1.834,.072,.072,.078],[1.851,.035,.041,.044],[1.857,.002,.003,.003]])
profile_curve=PchipInterpolator(profile[:,0],profile[:,1:4])
def dims(y):return profile_curve(y)
def anatomy(x,y):
    a=abs(x)
    return (.015*gaussian(x,y,0,1.675,.014,.043)+.022*gaussian(x,y,0,1.656,.014,.010)
            +.009*gaussian(a,y,.014,1.650,.007,.007)+.006*gaussian(a,y,.056,1.660,.030,.027)
            +.0051*gaussian(x,y,0,1.627,.029,.012)-.0045*gaussian(a,y,.045,1.694,.025,.014))
def front(x,y):
    rx,rz,_=dims(y)
    f=max(0.,1-(abs(x)/rx)**2.4)**(1/2.4)
    return -rz*f-anatomy(x,y)*f
def sculpt(p,a):
    x,y,z=p
    if np.cos(a)>0: p[2]=front(x,y)
    return p
rings=[(y,*dims(y)) for y in np.unique(np.r_[profile[:,0], np.linspace(1.58,1.75,46)])]
ellipse_profile(rings,skin,9,1,84,shape=sculpt)
# Ear rims, concha, pierced cobalt enamel stud.
for s in [-1,1]:
    ear=[]
    for r,w in [(0.02,.98),(.28,.94),(.58,.86),(.83,1.03),(.96,1.10),(1.,1.)]:
        row=[]
        for a in np.arange(28)*tau/28:
            dy=.028*np.cos(a);dz=.016*np.sin(a)
            row.append([s*(.093+.009*(1-r*.30)+.006*(w-1)*7+.63*dz*r-.20*dy*r),1.667+dy*r,.002+dz*r+.18*dy*r])
        ear.append(row)
    grid(ear,skin,9,1,[s,0,0],True)
    # Narrow double lash, tapered painted brow and iris assembled on the eye membrane.
    def eye(u):return .011+.063*u
    def ocular(u):
        line=1.688+.005*u; span=max(0,np.sin(pi*u))
        return line-.0069*span**.72,line+.0124*span**.73
    def eye_depth(x,y):
        # Cover the face continuously at the inner corner.
        return front(x,y)-.0023-.0027*max(0,1-((abs(x)-.042)/.033)**2)
    def white(u,v):
        x=s*eye(u);lo,hi=ocular(u);y=lo*(1-v)+hi*v
        return [x,y,eye_depth(x,y)]
    faceplate(white,color('e9e0cf'),part=3,size=(27,7))
    # Iris and pupil terminate exactly against the upper/lower lids, including at oblique angles.
    for radius,shade,zoff in [(.0111,'3b363c',.0005),(.0097,'728d87',.00085),(.0053,'2e3c40',.00115)]:
        def disc(u,v,rad=radius,zoff=zoff):
            a=(u-.5)*2; xabs=.0415+a*rad;x=xabs*s
            elo,ehi=ocular((xabs-.011)/.063); dy=rad*1.12*math.sqrt(max(0.,1-a*a))
            cy=1.6931;lo=max(elo,cy-dy);hi=min(ehi,cy+dy);y=lo+(hi-lo)*v
            return [x,y,eye_depth(x,y)-zoff]
        faceplate(disc,color(shade),part=3,size=(21,5))
    def dash(u,v,top=True,scale=.0036,loffset=0.):
        xabs=.011+.065*u
        lo,hi=ocular(min(1.,(xabs-.011)/.063))
        y=(hi if top else lo)+loffset+(v-.23)*scale*max(0.,np.sin(pi*u))**.57
        x=xabs*s;return [x,y,eye_depth(x,y)-.0019]
    faceplate(dash,ink,part=4,size=(28,3))
    faceplate(lambda u,v:dash(.37+.60*u,v,False,.00155),color('805956'),part=4,size=(20,3))
    faceplate(lambda u,v:dash(.09+.83*u,v,True,.00145,.0046),color('bb8072'),part=3,size=(18,3))
    def glint(u,v):
        x=s*.0392+(u-.5)*.0059;y=1.6964+(v-.5)*.0055*max(0,np.sin(pi*u))**.58
        return [x,y,eye_depth(x,y)-.0023]
    faceplate(glint,color('fff0ce'),part=3,size=(11,4))
    def brow(u,v):
        x=s*(.013+.058*u);y=1.714+.0064*np.sin(pi*u)+.002*u+(v-.35)*.0051*(np.sin(pi*u)**.53)
        return [x,y,front(x,y)-.0018]
    faceplate(brow,color('5a3f43'),size=(23,3))
    def nostril(u,v):
        x=s*(.008+.007*u);y=1.650+(v-.5)*.00135*np.sin(pi*u)
        return [x,y,front(x,y)-.0006]
    faceplate(nostril,color('b77d70'),size=(8,3))
def lip(u,v):
    x=(u-.5)*.052;mask=max(0,np.sin(pi*u))
    line=1.626+.0014*(1-mask)-.0004*np.cos(2*tau*u)
    y=line+(v-.5)*(.0048*mask**.76)
    return [x,y,front(x,y)-.0011*mask-.0003]
faceplate(lip,color('c38180'),size=(27,6))
def lip_seam(u,v):
    x,y,z=lip(u,.57);return [x,y+(v-.5)*.00125*max(0,np.sin(pi*u))**.38,z-.00065]
faceplate(lip_seam,color('875855'),size=(26,3))

# Close-fitting hair cap, cut above the eyes and down into a tidy layered nape.
def hair(a,t):
    c=np.cos(a);s=np.sin(a)
    end=1.59+.74*(1-c)+.092*np.sin(a-.18)+.045*np.sin(3*a+.7)
    k=.015+(end-.015)*t
    return np.array([.109*np.sin(k)*s+.005*(1-t),1.746+.126*np.cos(k),-.004-.119*np.sin(k)*c])
def hair_out(p):return (p-np.array([0.,1.745,-.004]))*np.array([1,1.0,1])
grid([[hair(a,t) for a in np.arange(60)*tau/60] for t in np.linspace(0,1,16)],color('916f64'),9,2,hair_out,True)
# Strands overlap the cap at the roots; a controlled crown part sweeps toward both temples.
# Paint a different midtone along each ridged lock, like a broad brush stroke.
for i,a in enumerate(np.arange(31)*tau/31):
    aa=(a+pi)%tau-pi
    end=1.67+.79*(1-np.cos(a))+.10*np.sin(a-.2)+.073*np.sin(4*a+.9)+.09*np.exp(-((aa+.31)/.33)**2)
    root=.15+.05*np.sin(i*3.7)
    rows=[];tones=[]
    for t in np.linspace(0,1,15):
        k=root+(end-root)*t
        ang=a+(.77 if aa<.64 else -.45)*(1-t)**1.26+.11*np.sin(pi*t)
        w=(.031+.145*np.sin(pi*(.05+.86*t))**.54)*(1-smooth((t-.70)/.30))+.0022
        row=[]
        for q in np.linspace(-1,1,7):
            theta=ang+w*q
            lift=.003+.0023*np.sin(t*pi)+.0023*(1-q*q)
            x=(.109+lift)*np.sin(k)*np.sin(theta)+.005*(1-t)
            y=1.746+(.126+lift)*np.cos(k)
            z=-.004-(.119+lift)*np.sin(k)*np.cos(theta)
            row.append([x,y,z])
            band=.50+.24*(1-abs(q))+.20*np.exp(-((k-.93-.12*np.sin(a))/.15)**2)*max(0,1-q*q)
            tones.append([band,.48,.44,0])
        rows.append(row)
    grid(rows,None,9,2,hair_out,tones=tones)
# Six broader forehead locks follow the comb direction. They sit on the cap,
# then turn onto the forehead near the tips, with a small free silhouette.
for j,(tip,root_angle,end,spread) in enumerate([(-1.28,.22,2.14,.24),(-.97,.38,1.98,.23),(-.65,.49,1.88,.24),(-.32,.67,1.82,.24),(.035,.77,1.80,.19),(.94,.56,2.05,.16)]):
    rows=[];tones=[]
    for t in np.linspace(0,1,23):
        k=.55+(end-.55)*t;theta=root_angle+(tip-root_angle)*smooth(t)
        w=spread*(.28+.72*np.sin(pi*(.07+.80*t))**.72)*(1-smooth((t-.67)/.33))+.002
        qrow=[]
        for q in np.linspace(-1,1,9):
            a=theta+w*q;l=.0058+.003*np.sin(pi*t)+.003*(1-abs(q))
            qrow.append([(.109+l)*np.sin(k)*np.sin(a)+.003*(1-t),1.746+(.126+l)*np.cos(k),-.004-(.119+l)*np.sin(k)*np.cos(a)])
            band=.50+.23*(1-abs(q))+.17*np.exp(-((k-1.08)/.16)**2)*max(0,1-q*q)
            tones.append([band,.48,.44,0])
        rows.append(qrow)
    grid(rows,None,9,2,hair_out,tones=tones)
# Relaxed city chore jacket, with a real open front over a fine-rib Henley.
# The pattern follows the chest and each pocket has its own lip, bellows and flap.
body=np.array([[.885,.222,.138,.128],[.895,.224,.141,.132],[.908,.224,.138,.130],[.922,.219,.133,.128],[.963,.194,.119,.115],[1.045,.164,.098,.101],[1.12,.157,.095,.099],[1.22,.166,.108,.109],[1.32,.178,.113,.114],[1.391,.190,.115,.111],[1.433,.204,.099,.106],[1.465,.192,.084,.093],[1.482,.128,.066,.077],[1.491,.063,.052,.052]])
def torso(y):
    return tuple(np.interp(y,body[:,0],body[:,i]) for i in (1,2,3))
def shell(angle,y,depth=0.):
    rx,f,r=torso(y);a=angle;c=np.cos(a);s=np.sin(a)
    wave=(.0024*np.sin(10*a+2.6*np.sin(4*y))+.0015*np.sin(19*a-11*y))*(1-.39*smooth((y-1.37)/.12))
    return np.array([(rx+depth+wave)*s,y,-c*((f if c>=0 else r)+depth+wave)])
def opening(y):
    return .123+.30*smooth((y-1.24)/.245)+.048*(1-smooth((y-.90)/.11))
def panel(u,y):
    angle=opening(y)+(tau-2*opening(y))*u
    return shell(angle,y)
def torso_out(p):
    return np.stack((p[:,0],.12*(p[:,1]-1.21),p[:,2]),axis=1)
def body_front(x,y):
    rx,f,r=torso(y)
    return shell(np.arcsin(np.clip(x/rx,-.996,.996)),y)[2]
heights=np.unique(np.r_[body[:,0],np.linspace(.885,1.491,24)])
grid([[shell((2*u-1.)*(opening(y)+.10),y,-.0055) for u in np.linspace(0,1,19)] for y in heights],color('e6ceaa'),0,0,[0,0,-1])
ellipse_profile([(1.473,.111,.064,.068),(1.490,.072,.055,.057),(1.499,.058,.05,.05)],color('deceb0'),0,segments=42)
ellipse_profile([(1.488,.063,.052,.052),(1.499,.060,.051,.051),(1.508,.058,.05,.05)],color('ddc9a9'),0,segments=44)
heights=np.unique(np.r_[body[:,0],np.linspace(.885,1.491,24)])
grid([[panel(u,y) for u in np.linspace(0,1,70)] for y in heights],color('f4ead5',1),0,0,torso_out)
def bound_patch(points,amt,mat,bone=0,part=0):
    rows=[]
    for left,right in points:
        row=[]
        for t in np.linspace(0,1,8):
            x,y=np.array(left)*(1-t)+np.array(right)*t;z=body_front(x,y)-amt
            row.append([x,y,z])
        rows.append(row)
    grid(rows,mat,bone,part,[0,0,-1])
for s in [-1,1]:
    # Wide turned collar tapering into the placket. Contrast topstitch discreetly picks out its edge.
    pts=[((s*.063,1.485),(s*.083,1.480)),((s*.051,1.454),(s*.112,1.455)),((s*.034,1.419),(s*.089,1.399)),((s*.029,1.398),(s*.066,1.366))]
    bound_patch(pts,.0058,color('d2c9b3',.80))
    ykeys=np.linspace(.905,1.420,21)
    pts=[]
    for y in ykeys:
        x=torso(y)[0]*np.sin(opening(y))*s
        pts.append(((x,y),(x+s*.0022,y)))
    bound_patch(pts,.0029,color('bdab83',.54))
    # A diagonal hand opening and a shaped square pocket, smaller chest pocket on one side.
    def pocket(x,y,w,h):
        bound_patch([((s*(x+.006),y),(s*(x+w-.007),y)),((s*x,y+.008),(s*(x+w),y+.008)),((s*x,y+h),(s*(x+w),y+h-.008))],.0048,color('e7dcc4',.97))
        bound_patch([((s*(x-.001),y+h-.001),(s*(x+w+.001),y+h-.009)),((s*(x-.001),y+h+.007),(s*(x+w+.001),y+h-.001))],.007,color('c5b9a4',.82))
    pocket(.069,.947,.079,.083)
    if s==-1:pocket(.060,1.269,.079,.057)
    # A continuous graded sleeve. The cap is partially sewn into the torso and
    # the elbow blends between upper arm and wrist instead of exposing a joint.
    sleeve=np.array([[.890,.382,.039,.044],[.898,.379,.041,.046],[.925,.369,.043,.048],[.931,.367,.047,.050],[1.025,.339,.052,.057],[1.124,.313,.055,.061],[1.162,.302,.053,.058],[1.20,.292,.060,.063],[1.287,.271,.066,.069],[1.374,.248,.068,.073],[1.420,.228,.069,.073],[1.449,.213,.064,.070],[1.470,.195,.056,.056],[1.480,.179,.035,.043],[1.481,.161,.015,.024]])
    armrows=[];starts=len(verts)
    for y,x,rx,rz in sleeve:
        armrows.append([[s*(x+rx*np.sin(a)),y,.008-rz*np.cos(a)] for a in np.arange(36)*tau/36])
    def arm_normal(p):
        center=np.interp(p[:,1],sleeve[:,0],sleeve[:,1])
        return np.stack((p[:,0]-center*s,.09*(p[:,1]-1.27),p[:,2]-.008),axis=1)
    grid(armrows,color('ece1c8',.97),3 if s>0 else 1,0,arm_normal,True)
    for i in range(starts,len(verts)):
        x,y,z=verts[i];upper=3 if s>0 else 1
        if y<1.23:
            bones[i]=[upper+1,upper];masks[i]=[float(smooth((y-1.105)/.125)),0]
        else:
            bones[i]=[upper,0];masks[i]=[float((1-smooth((abs(x)-.155)/.070))*smooth((y-1.404)/.062)),0]
        if y<.930:colors[i]=color('b9b29e',.78)
# Contrast top button, three fly buttons down the shirt; sewn line and metallic face.
for y in [1.445,1.403,1.361]:
    def button(u,v,cy=y):
        x=(u-.5)*.0085;h=.0038*np.sin(pi*u)**.57
        return [x,cy+(v*2-1)*h,body_front(x,cy)+.0001-.0021*np.sin(pi*u)]
    faceplate(button,color('776454'),bone=0,size=(12,4))

# Waist and hip cloth bridges connect the two leg bind zones to the jacket hem;
# below the yoke each leg takes its own stride without shifting the jacket.
denim=color('4f5968',.26)
ellipse_profile([(.880,.180,.092,.094),(.902,.204,.117,.109),(.946,.183,.116,.110),(.968,.17,.108,.103)],denim,0,segments=52)
for side in [-1,1]:
    thigh=5 if side<0 else 7;start=len(verts)
    ellipse_profile([(.819,.092,.10,.090),(.847,.102,.109,.100),(.880,.104,.113,.104),(.910,.101,.115,.103),(.934,.089,.107,.099),(.945,.078,.098,.090)],denim,thigh,segments=40,centre=(side*.101,0.))
    for i in range(start,len(verts)):
        bones[i]=[thigh,0];masks[i]=[float(smooth((verts[i][1]-.842)/.103)),0]
# Paired trainers. Keep the sole plane and length on the actual v40 foot bind.
for side in [-1,1]:
    cx=side*.105;bone=10 if side<0 else 11
    def shoe(profile,shade):
        rows=[]
        for y,rx,front,rear,shift in profile:
            row=[]
            for a in np.arange(42)*tau/42:
                co=np.cos(a);si=np.sin(a)
                x=rx*np.sign(si)*abs(si)**.83*(1.+.095*co)
                z=-(front if co>=0 else rear)*np.sign(co)*abs(co)**.77+shift
                row.append([cx+x,y,z])
            rows.append(row)
        def shoe_normal(p):return np.stack((p[:,0]-cx,(p[:,1]-.045)*.45,p[:,2]+.045),axis=1)
        grid(rows,color(shade),bone,0,shoe_normal,True)
    shoe([(.005,.046,.161,.069,-.011),(.011,.056,.178,.075,-.009),(.029,.058,.180,.076,-.008),(.036,.056,.176,.074,-.008)],'c9c1ad')
    shoe([(.033,.056,.174,.073,-.007),(.051,.056,.173,.071,-.007),(.063,.053,.162,.07,-.006),(.077,.050,.137,.066,-.004),(.102,.049,.075,.060,-.003),(.128,.042,.052,.055,.001),(.153,.041,.045,.044,.003),(.163,.037,.041,.039,.003)],'566264')
    # Socks span the animated ankle between the rigid shoe and the shin.
    shin=6 if side<0 else 8;start=len(verts)
    ellipse_profile([(.085,.040,.040,.044),(.120,.041,.044,.046),(.164,.041,.046,.047),(.197,.040,.043,.044),(.220,.037,.040,.041)],color('525866'),bone,segments=28,centre=(cx,0.))
    for i in range(start,len(verts)):
        bones[i]=[bone,shin];masks[i]=[float(smooth((verts[i][1]-.092)/.085)),0]
    # Facing and fine heel seam; lace bridge sits on the sloping instep.
    def shoe_top(z):return np.interp(z,[-.16,-.135,-.077,-.053],[.065,.079,.102,.125])
    for j in range(3):
        z=-.120+j*.020
        def lace(u,v,z=z):
            zz=z+.004*np.sin(pi*u);x=cx+(u-.5)*.055
            return [x,shoe_top(zz)-.011*((x-cx)/.032)**2+.0022,zz+(v-.5)*.0025]
        grid([[lace(u,v) for u in np.linspace(0,1,9)] for v in [0,1]],color('c2c9b9'),bone,0,[0,1,-.5])
# Retain the existing hands and trousers, including their original bone weights.
keep=np.all(np.isin(b0[t0,0],[5,6,7,8]),axis=1)|np.all(np.isin(b0[t0,0],[2,4])&(m0[t0,1]==1),axis=1)
old=t0[keep];used,unindexed=np.unique(old,return_inverse=True);start=len(verts);v=v0[used].copy();c=c0[used].copy()
for i,p in enumerate(v):
    bone,part=b0[used[i],0],m0[used[i],1];x,y,z=p
    if part==0 and bone in (5,6,7,8):
        c[i]=color('4f5968',.26)
verts.extend(v);norms.extend(n0[used]);colors.extend(c);bones.extend(b0[used]);masks.extend(m0[used]);faces.extend(unindexed.reshape(-1,3)+start)
def pack(path):
    with open(path,'wb') as f:
        for i,ar in enumerate((verts,norms,colors,bones,masks,faces)):
            buf=np.asarray(ar,dtype='<i4' if i==5 else '<f4').tobytes()
            f.write(struct.pack('<I',len(buf)));f.write(buf)
pack(work/'art.bin')
print('Commuter',len(verts),'vertices',len(faces),'triangles')
