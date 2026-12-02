"""Bake architectural landmarks into their actual openings, rooftop tenancies and surveyed soffits."""
from geometry import Builder,v,UP,unit,math,np,Path
import json,sys,random
from PIL import Image,ImageDraw
import outlet,rain_garden
here=Path(__file__).resolve().parent;root=here.parents[2];work=Path(sys.argv[1]);work.mkdir(exist_ok=True,parents=True)
def read(p):return json.loads(p.read_text())
maps=read(root/'source/v32/map-data.json')[:15]; records=[]
gold='D9AD6E'; bronze='AC7547'; ink='293F51'; ivory='F1DEBA'; teal='257F84'; coral='DB765D'
def arch(B,a,b,y,height,col):
    pts=[];other=[]
    for t in np.linspace(0,1,19):
        x=a+(b-a)*t
        curve=math.sin(math.pi*t)**.94
        pts.append(v(x,y+height*curve,-.16));other.append(v(x,y+height*curve+.16+.22*curve,.16))
    B.path(pts,.075,col,'metal');B.path(other,.087,col,'metal')
    for i in range(0,len(pts)-1,2):B.beam(pts[i],other[i+1],.025,.025,gold,'metal',5)
    return lambda x:y+height*math.sin(math.pi*np.clip((x-a)/(b-a),0,1))**.94

def sail_leaf(B,base,tip,width,forward,clrs):
    base,tip=np.array(base),np.array(tip);vec=tip-base
    cross=unit(np.cross(unit(vec),unit(np.array(forward))))
    normal=unit(np.cross(cross,unit(vec)))
    outlines=[]
    for t in np.linspace(0,1,9):
        centre=base+t*vec+normal*math.sin(math.pi*t)*width*.20
        depth=math.sin(math.pi*t)**.82
        outlines.append([centre-cross*width*depth,centre+normal*width*.36*depth,centre+cross*width*.78*depth])
    for i in range(8):
        for s in range(2):
            p=[outlines[i][s],outlines[i+1][s],outlines[i+1][s+1],outlines[i][s+1]]
            for a,b,c in [(0,1,2),(2,3,0)]:B.blade([p[a],p[b],p[c]],clrs[s],thick=.025)
    B.path([r[1] for r in outlines],.027,gold,'metal',5)

def hanging(B,t,yt,pt):
    B.beam(v(t,yt,-.13),pt,.019,.026,'AA987A','metal',6)

def folded_spiral(B,arc):
    """A city's folded-map mobile. The continuous spine is visible under the 2F soffit."""
    def line(t):
        turn=math.tau*(1.18*t+.12)
        radius=2.38*(.33+.67*math.sin(t*math.pi)**.58)
        return v(2.2+radius*math.cos(turn),9.15-5.97*t,-.28+radius*.79*math.sin(turn))
    for strand in [0,1]:
        stations=[]
        for t in np.linspace(0,1,56):
            angle=math.tau*(1.18*t+.12)
            rad=v(math.cos(angle),0,math.sin(angle));tangent=unit(line(min(1.,t+.001))-line(max(0.,t-.001)))
            side=unit(np.cross(tangent,rad));rad=unit(np.cross(side,tangent))
            width=.12+.59*math.sin(t*math.pi)**.44
            coat=width*(1. if strand==0 else .64)
            spine=line(t)+rad*(.03 if strand==0 else .22)+side*(0. if strand==0 else -.72)
            stations.append((spine-side*coat,spine+rad*.28,spine+side*coat))
        for a,b in zip(stations,stations[1:]):
            for i in range(2):
                p=[a[i],b[i],b[i+1],a[i+1]]
                for ia,ib,ic in [(0,1,2),(2,3,0)]:
                    B.blade([p[ia],p[ib],p[ic]],[["278990","BAD4BF"],["CF795E","E3B081"]][strand][i],thick=.046)
        B.path([r[2] for r in stations],.027,"DABC83","metal",6)
        at=stations[0][1];hanging(B,at[0],arc(at[0]),at)
    lower=line(1)
    B.ring(lower+UP*.02,v(0,0,1),.13,.057,.045,gold,20)

def roof_leafs(B,lo,hi,variant):
    arc=arch(B,lo,hi,10.54,2.0+variant*.32,gold)
    palettes=[['298C9B','62ADAA'],['E8876A','BF5848'],['52708E','2D5069'],['E9D5B1','B7A48A']]
    count=7 if variant==0 else 5
    for j in range(count):
        if variant==0 and j in (3,4):continue
        t=j/(count-1);x=lo*.65+(hi*.65-lo*.65)*t;h=arc(x)
        start=v(x,9.7+math.sin(j*1.82)*.57,-.28)
        end=start+v(1.7+1.3*math.cos(j*.6),-3.1-.65*math.sin(t*math.pi),(-1 if j%2 else 1)*(2.25+.65*math.cos(j)))
        hanging(B,x,h,start);sail_leaf(B,start,end,.82+.4*math.sin(t*math.pi),v(.12,.25,1),palettes[(j+variant)%4])
        # Forked smaller leaf on the far side shares the same suspension.
        end2=start+v(-1.5,-1.9,1.4 if j%2 else -1.75)
        sail_leaf(B,start,end2,.52,v(.2,.4,1),palettes[(j+variant+2)%4])
    if variant==0:folded_spiral(B,arc)
    B.provenance['support']='3F aperture slab lip; span passes through the stacked void'

def timepiece(B,lo,hi):
    # Meter-scale enamel face, double-sided bezel with engraved hour and minute indices.
    arc=arch(B,lo,hi,10.54,1.45,bronze);cy=8.15;center=v(0,cy,0);axis=v(0,0,1);r=2.42
    for x in [-1.48,1.48]:
        top=cy+math.sqrt(r*r-x*x)
        B.beam(v(x,arc(x),-.1),v(x,top,0),.057,.066,gold,'metal')
        B.ring(v(x,top+.03,.018),axis,.18,.056,.058,bronze,24)
    B.beam(center-axis*.19,center+axis*.19,r*.89,r*.89,'41656B','enamel',88)
    B.ring(center,axis,r+.075,.16,.16,bronze);B.ring(center,axis,r-.086,.095,.196,gold)
    B.ring(center,axis,r-.23,.064,.205,ivory);B.ring(center,axis,r*.70,.022,.21,'A3B7AB')
    for k in range(60):
        theta=math.tau*k/60;dx=v(math.sin(theta),math.cos(theta),0);side=v(dx[1],-dx[0],0)
        is_hour=k%5==0;l=r*(.15 if is_hour else .045);w=(.055 if is_hour else .018);p=center+dx*(r-.37)
        for s in [-1,1]:
            d=v(0,0,.218*s)
            B.blade([p+side*w+d,p-side*w+d,p-side*w*.70-dx*l+d,p+side*w*.70-dx*l+d],ivory if is_hour else 'C5A875',thick=.026)
    B.clock=True;B.provenance['support']='3F 時の広場 slab at main opening; clock hangs above 1F and out of the transfer aisle'

def wing(B,lo,hi):
    arc=arch(B,lo,hi,10.54,1.9,bronze);cent=v(0,7.5,0)
    colors=[['267D78','639E8B'],['81A392','ABBE9E'],['507585','8BA5A1']]
    for side in [-1,1]:
        for i in range(7):
            start=cent+v(side*i*.61,.15*i,.15);end=start+v(side*(4.4+.73*i),2.6+.085*i,-1.65+.40*i)
            sail_leaf(B,start,end,.83-.045*i,v(.1,.4,1),colors[i%3])
            if i in [0,3,6]:hanging(B,end[0],arc(end[0]),end)
    B.provenance['support']='folded feather ribs suspended from the 翼 aperture'

def light_bloom(B,lo,hi):
    arc=arch(B,lo,hi,10.54,2.22,bronze)
    for i in range(11):
        a=i*math.tau/11;w=1.00+.20*math.cos(a*2)
        base=v(math.cos(a)*1.15,6.8,math.sin(a)*1.15);tip=v(math.cos(a)*5.3,9.9+.8*math.sin(a*2),math.sin(a)*4.3)
        sail_leaf(B,base,tip,w,v(0,1,0),[['D88C49','F4CE81'],['E9C57E','F6E2B1'],['A76E50','DBA76D']][i%3])
        if i in [0,3,6,9]:
            B.beam(v(tip[0],arc(tip[0]),0),tip,.025,.025,bronze,'metal')
    B.ring(v(0,6.9,0),UP,1.46,.15,.08,gold);B.provenance['support']='brass reflecting petals at 光の広場 around an open centre'

def aperture_scenes():
    for w in 'AB':
        row=next(d for d in maps if d['wing']==w and d['label']=='3F')
        from shapely.geometry import Polygon,LineString
        apertures=[]
        for i in row['items']:
            if i['kind']=='吹抜':
                ring=np.array(i['geometry'][0][0])+np.array([429.,-46.]);poly=Polygon(ring)
                if poly.area>300:apertures.append(poly)
        apertures.sort(key=lambda p:p.centroid.x)
        names=['west_mobile','south_folds','east_fans'] if w=='A' else ['wing_gallery','hours_clock','sun_court']
        for ix,(code,poly) in enumerate(zip(names,apertures)):
            p=poly.centroid
            # The west escalator bank runs through the geometric centre of the void.
            # The northern transverse bay is clear of all six escalator travel envelopes.
            z=p.y-8.0 if (w=="B" and ix==0) else p.y
            cross=poly.intersection(LineString([(p.x-100,z),(p.x+100,z)]))
            left,_,right,_=cross.bounds;x=(left+right)/2;lo=left-x-.36;hi=right-x+.36
            B=Builder(work,w+'_'+code,[x,0,z],reach=38)
            if w=='A':roof_leafs(B,lo,hi,ix)
            else:[wing,timepiece,light_bloom][ix](B,lo,hi)
            B.provenance['wing']=w;B.provenance['floor']='1F,2F,3F';records.append(B.write())

def make_roofs():
    """Rooftop shop boundaries supply the eave lines. The inner garden remains uncovered."""
    probes=read(here/'roof-wall-probes.json')
    d=next(d for d in maps if d['wing']=='C' and d['label']=='RF')
    profiles=[
        [(-1,0),(-.17,2.9),(.12,2.9),(1,0)],
        [(-1,.1),(-.4,1.1),(-.12,2.65),(.04,2.8),(.40,1.05),(1,.2)],
        [(-1,0),(-.38,1.65),(-.35,2.65),(.10,3.55),(.37,2.15),(.40,1.2),(1,0)],
        [(-1,1.9),(-.16,.30),(.18,.30),(1,2.0)],
        [(-1,.16),(-.53,1.15),(-.03,3.15),(.20,2.0),(.65,1.05),(1,.16)],
        [(-1,.0),(-.16,1.9),(-.10,3.15),(.16,3.15),(.22,1.9),(1,.0)]
    ]
    colors=[['649788','88AA97'],['B96F56','D29171'],['54828C','779B9C'],['B88457','C99766'],['79868F','9C9FAC'],['AC725E','C6876E']]
    names=['reed_hall','kiln_house','rain_lantern','orchard_fold','book_gable','garden_monitor']
    for j,i in enumerate(k for k in d['items'] if k['kind']=='店舗'):
        corners=np.array(i['geometry'][0][0][:4])+[429.,-46.]
        mid=corners.mean(axis=0);ux=unit(corners[1]-corners[0]);uz=np.array([-ux[1],ux[0]])
        yaw=math.atan2(-ux[1],ux[0]);w=np.linalg.norm(corners[0]-corners[1]);depth=np.linalg.norm(corners[0]-corners[3])
        B=Builder(work,'C_'+names[j], [*mid[:1],16.4,mid[1]],yaw,reach=125)
        sign=1 if (corners[3]-corners[0])@uz>0 else -1
        h=4.35;hw=w*.5;hd=depth*.5
        profile=profiles[j];roofcol=colors[j]
        # Closest existing solid perimeter on each quadrant using actual Godot Jolt hits.
        hits=[]
        for wx,wz,layers in probes[i['id']][1:]:
            if not layers:continue
            y=layers[0][0];point=np.array([wx,wz])-mid;x,z=float(point@ux),float(point@uz)
            if y>=17.48 and layers[0][1].startswith('WorldCollision'):hits.append((x,z,y-16.4))
        supports=[]
        for sx in [-1,1]:
            for sz in [-1,1]:
                key=min((p for p in hits if p not in supports),key=lambda p:(p[0]-sx*hw*.92)**2+(p[1]-sz*hd)**2)
                supports.append(key)
        assert len(supports)==4
        for x,z,y in supports:
            B.beam(v(x,y-.025,z),v(x,h+.12,z),.10,.11,'635650','enamel')
            B.beam(v(x,y+.04,z),v(x,y+.18,z),.134,.134,bronze,'metal')
            B.beam(v(x,h-.57,z),v(x*.87,h+0.04,math.copysign(hd,z)),.054,.064,'A48367','metal')
        truss_color=['7D5E49','755A48','695B51','716456','684B3B','735C4D'][j]
        def points(x,extra=0):
            return [v(x,h+height+extra,side*(hd+.25)*sign) for side,height in profile]
        # Continuous perimeter ring ties masonry supports with each roof truss.
        for z in [-hd,hd]:
            B.beam(v(-hw-.20,h,z),v(hw+.2,h,z),.123,.123,truss_color,'enamel')
        for x in [-hw,hw]:B.beam(v(x,h,-hd),v(x,h,hd),.135,.135,truss_color)
        for x,z,y in supports:
            B.beam(v(x,h-.01,z),v(x,h,math.copysign(hd,z)),.09,.09,truss_color)
        for x in np.linspace(-hw+.12,hw-.12,7):
            p=points(x,-.11);B.path(p,.092,truss_color)
            B.beam(p[0]-v(0,.04,0),p[-1]-v(0,.04,0),.105,.105,truss_color)
            for target in p[1:-1:2]:B.beam(v(x,h-.055,0),target,.055,.055,'A38B70','metal')
        for k in range(len(profile)-1):
            # Baked standing seam cladding and deep, open end gables.
            xa=-hw-.36;xb=hw+.36;pa=points(xa);pb=points(xb)
            B.blade([pa[k],pb[k],pb[k+1],pa[k+1]],roofcol[k%2],thick=.13)
            B.beam(pa[k],pb[k],.045,.045,'CBD0BE','metal')
            for x in np.linspace(xa+.30,xb-.30,max(3,int(w/.82))):
                p=points(x,.086)
                B.beam(p[k],p[k+1],.019,.019,roofcol[1],'metal',5)
        for x in [-hw-.36,hw+.36]:
            p=points(x);B.path(p,.076,'DBCCAA','metal')
            frame_mid=v(x,h+.12,0)
            for a in p[1:-1]:B.beam(frame_mid,a,.041,.041,'DFB77E','metal')
        B.provenance=dict(wing='C',floor='RF; views from 1F–3F',source=i['id'],support_posts=[list(q) for q in supports],supported_by='WorldCollision on existing rooftop tenant perimeter')
        records.append(B.write())

def lower_soffits():
    # Actual structural soffits at market entrances, set at least 3.2 m over the floor.
    # Each object is a lantern with a recognisable volume as seen from both directions.
    for zone in read(root/'source/v36/public-courts.json'):
        if zone['floor']!='B1' or not zone['canopy']:continue
        w=zone['wing'];j=int(zone['zone'][-1]);p=zone['p'];n=zone['n']
        B=Builder(work,w+'_market_lantern_'+str(j),p,math.atan2(n[0],n[2]),reach=6)
        top=min(zone['soffit_samples_y'])-p[1];r=min(zone['size'][0]*.44,1.63)
        palette={'A':['A65D49','E7AF73','F7E8C6'],'B':['437B75','86A08B','EFDBAF'],'C':['638498','BB8D65','EDD7A8']}[w]
        for s in [-1,1]:
            B.beam(v(.73*r*s,top+.012,-.38),v(.73*r*s,top-.45,-.38),.03,.03,bronze,'metal')
            B.beam(v(.73*r*s,top+.012,.38),v(.73*r*s,top-.45,.38),.03,.03,bronze,'metal')
        for a,b in [(-1,-.54),(-.54,.54),(.54,1)]:
            for s in [-1,1]:
                B.beam(v(a*r,top-.45,s*.38),v(b*r,top-.45,s*.38),.038,.038,gold,'metal')
        if w=='A':
            for i in range(9):
                x=(i/8-.5)*1.85*r;base=v(x,top-.42,-.32);end=v(x+.18,top-.88-.34*math.sin(math.pi*i/8),.31)
                sail_leaf(B,base,end,.15,v(.6,.2,1),[palette[i%3],palette[(i+1)%3]])
        else:
            for side in [-1,1]:
                for i in range(11):
                    a=(i/10-.5)*r*1.75;b=(min(i+1,10)/10-.5)*r*1.75
                    line=lambda x:top-.91-.24*math.cos((x/r)*math.pi+j*.25)
                    if a==b:continue
                    B.blade([v(a,top-.45,side*.36),v(b,top-.45,side*.36),v(b,line(b),side*.25),v(a,line(a),side*.25)],palette[2 if i%4 else (j%2)],thick=.023)
                    B.beam(v(a,top-.45,side*.37),v(a,line(a),side*.26),.018,.018,bronze,'metal',5)
        B.provenance=dict(wing=w,floor='B1',source=zone['zone'],clearance_m=round(top-1.40,2));records.append(B.write())

def roof_gardens():
    # Rooftop skyline pieces attach at the verified existing posts in seating bays.
    accepted={'A-RF-2','A-RF-3','A-RF-4','A-RF-18','B-RF-26','B-RF-27','B-RF-29','B-RF-30'}
    for r in read(root/'source/v39architecture/landmarks.json'):
        if r[2] not in accepted:continue
        _,w,code,x,z,y,yaw,*_=r
        B=Builder(work,code.replace('-','_')+'_crown',[x,y,z],yaw,reach=28)
        for sx in [-1.53,.52]:B.beam(v(sx,2.75,-.29),v(sx,3.48,-.29),.055,.047,bronze,'metal')
        B.beam(v(-1.65,3.42,-.29),v(.65,3.42,-.29),.068,.068,gold,'metal')
        if w=='A':
            for j in range(5):
                u=j/4;s=-1.43+u*1.85
                sail_leaf(B,v(s,3.40,-.29),v(s+.74,4.05+1.12*math.sin(math.pi*u),-.24+.45*math.cos(u*2)),.27,v(0,.1,1),[['45828B','86AFAC'],['CD7863','E7AB81'],['72899B','465F77']][j%3])
        else:
            for j in range(3):
                start=v(-1.36+j*.72,3.43,-.29);axis=v(.15,0,1);size=.44+.08*math.sin(j*math.pi/2)
                B.ring(start+UP*size,axis,size,.09,.064,['719D85','B28C56','4B7B79'][j],36,'enamel')
                B.beam(start+UP*.10,start+UP*(size*1.8),.017,.017,gold,'metal')
        B.provenance=dict(wing=w,floor='RF',source=code);records.append(B.write())

def courtyard_trees():
    # Rebuild the crown and trunk branching at established planting positions in the rain garden.
    # Boughs start above pedestrian heads, the narrow collars sit within existing tree bases.
    for j,(x,z) in enumerate(read(root/'source/v38/courtyard-trees.json')):
        B=Builder(work,'C_rain_garden_'+str(j+1),[x,.04,z],reach=70);rng=random.Random(4909+j)
        height=[10.2,12.4,9.55][j];crowns=[]
        def limb(q,tip,thickness):
            elbow=q*.48+tip*.52+v(rng.uniform(-.12,.12),.12,rng.uniform(-.14,.14))
            B.beam(q,elbow,thickness,thickness*.81,'705644','enamel')
            B.beam(elbow,tip,thickness*.81,thickness*.58,'97745A','enamel')
        trunk=[v(0,.0,0),v(-.10,2.65,.07),v(.28,height*.54,.09),v(-.12,height*.77,-.21)]
        for k in range(3):B.beam(trunk[k],trunk[k+1],.30-.059*k,.25-.059*k,'785C49','enamel',12)
        for k in range(11):
            ang=k*2.399+j*.9;r=(2.9-.95*k/11)*(height/10);base=trunk[2] if k<7 else trunk[3]
            center=v(math.sin(ang)*r*.69,height*(.56+.2*k/11),math.cos(ang)*r*.69);limb(base,center,.125)
            for n in range(3):
                a=ang+(-1+n)*.52;tip=v(math.sin(a)*r*(.85+.12*n),height*(.64+.22*k/11)+rng.uniform(-.18,.40),math.cos(a)*r*(.85+.12*n))
                limb(center,tip,.069);crowns.append((tip,rng.uniform(.85,1.36)))
        crowns.append((trunk[-1]+UP*.65,1.65))
        # Overlapping cutout leaf clusters use hemispherical placements at multiple orientations,
        # with branch colour baked per crown. No transparency sorting or camera-dependent billboards.
        for tip,r in crowns:
            for l in range(10):
                az=l*2.399+rng.uniform(-.22,.22);lift=rng.uniform(.25,.97)
                normal=unit(v(math.cos(az),lift,math.sin(az)));u=unit(np.cross(UP,normal))
                vertical=unit(np.cross(normal,u))
                mid=tip+v(math.cos(az)*r*.64,r*.13+lift*r*.3,math.sin(az)*r*.64)
                size=r*rng.uniform(.83,1.25);u=u*size;vertical=vertical*(size*.75)
                c=rng.choice([['699A75','87A376','A5BA7A','A3B97B'],['517E71','64A284','85A478','B2BA7F'],['779D74','A0B97A','B0BD78','8BAF79']][j])
                for flip in [False,True]:
                    points=[mid-u-vertical,mid+u-vertical,mid+u+vertical,mid-u+vertical]
                    uv=[(0,1),(1,1),(1,0),(0,0)]
                    B.face(points[::-1] if flip else points,c,'leaves',normal if not flip else -normal,uv[::-1] if flip else uv)
        B.provenance=dict(wing='C',floor='1F; views from 2F/3F/RF',source='L-2 rain garden existing trunk')
        records.append(B.write())

def leaf_print():
    rng=random.Random(424);img=Image.new('RGBA',(384,384));d=ImageDraw.Draw(img)
    for side in [-1,1]:
        for j in range(28):
            f=j/28;y=329-f*269;x=189+side*(63+52*math.sin(f*math.pi))*(1-abs(f-.55)*.93)
            d.line([(185,365),(191,219),(197,29)],fill='#A5B395',width=4)
            d.line([(190,y+35),(x,y-13)],fill='#B8C49D',width=3)
            for k in range(8):
                ax=x+side*rng.uniform(-24,43);ay=y+rng.uniform(-26,21);w=rng.uniform(5,11);h=rng.uniform(10,22)
                shade=rng.randint(189,250);c=(shade,shade,int(shade*.91),255)
                d.polygon([(ax-w,ay+3),(ax-w*.65,ay-h*.47),(ax+w*.17,ay-h),(ax+w,ay-3),(ax+w*.7,ay+h*.54),(ax-w*.18,ay+h)],fill=c)
    img.save(work/'foliage.png')

if __name__=='__main__':
    aperture_scenes();make_roofs();lower_soffits();roof_gardens();courtyard_trees();leaf_print()
    records.extend(rain_garden.build(root,read,work,maps))
    records.extend(outlet.bake(read(here/'outlet-undercroft-probes.json'),work))
    (work/'geometry.json').write_text(json.dumps(records,ensure_ascii=False))
    print(len(records),'landmarks',sum(s['triangles'] for s in records),'triangles')
