"""Author a real planted stormwater garden inside the C L-2 landscape parcel."""
import math,random
from shapely import affinity
from shapely.geometry import Polygon,Point,box,shape
from shapely.ops import unary_union
from geometry import Builder,v,UP,np,unit
def mix(c,d,t):
    a=bytes.fromhex(c);b=bytes.fromhex(d);w=max(0.,min(1.,t))
    return bytes(round(x+w*(y-x)) for x,y in zip(a,b)).hex()
def clamp(v):return min(1.,max(0.,v))
def build(root,read,work,maps):
    row=next(a for a in maps if a['wing']=='C' and a['label']=='1F')
    item=next(i for i in row['items'] if i['id']=='L-2' and i['kind']=='庭園')
    parcel=affinity.translate(Polygon(item['geometry'][0][0]),429.,-46.)
    nav_path=read(root/'source/v30/navigation/index.json')['normal-C-1F'][6:]
    nav=unary_union([Polygon(p[0],p[1:]) for p in read(root/nav_path)['walk_polygons']])
    pads=[shape(p['geometry']) for p in read(root/'source/v16/commons.json')['pads']]
    dog=read(root/'source/v28/terrain-plan.json');pads.extend([Polygon(dog['garden']),Polygon(dog['neck'])])
    boundary=parcel.buffer(-1.2).difference(nav.buffer(2.2)).difference(unary_union(pads).buffer(1.4))
    creek=lambda x:-333.5+.425*(x-9)+2.13*math.sin((x-12)*.15)+.65*math.cos(x*.23)
    wet=lambda x:1.25+.46*math.cos(x*.20)
    def sample(x,z):
        d=z-creek(x);a=abs(d);margin=boundary.exterior.distance(Point(x,z));fade=clamp(margin/1.65)
        rim=math.exp(-((a-5.4)/3.2)**2)
        rise=.024+fade*(.052+.69*rim*(.76+.24*math.sin(x*.17+d*.21))+.08*math.sin(x*.23)*math.cos(z*.31)*rim)
        stone=mix('A99E89','C7BA9C',.52+.31*math.sin(x*.71+z*.53))
        bank=mix('526F66','93A46E',.54+.35*math.sin(x*.2+d*.38))
        grass=mix('718B64','8B9870',.5+.35*math.sin(x*.19)*math.sin(z*.37))
        col=mix(mix(stone,bank,clamp((a-wet(x))/.85)),grass,clamp((a-7.3)/3.8))
        return rise,mix('829272',col,fade),d
    groups=[]
    for k,(left,right) in enumerate([(7.0,30.),(30.,54.),(54.,80.)]):
        cut=box(left,-345,right,-296);area=boundary.intersection(cut);mid=area.centroid
        B=Builder(work,'C_rainbed_'+str(k+1),[mid.x,-.02,mid.y],reach=100)
        def pt(x,h,z):return v(x-mid.x,h,z-mid.y)
        # One continuous terrain, cut at the two district boundaries only after height sampling.
        # Roads, merchant reservations and outdoor venues have already been subtracted above.
        for x in np.arange(left,right,1.):
            for z in range(-336,-303):
                tile=area.intersection(box(x,z,min(x+1,right),z+1))
                if tile.area<1.e-6:continue
                for geom in ([tile] if tile.geom_type=='Polygon' else list(getattr(tile,'geoms',[]))):
                    if geom.geom_type!='Polygon':continue
                    co=list(geom.exterior.coords)[:-1]
                    if len(co)<3:continue
                    for j in range(1,len(co)-1):
                        h=[];colors=[]
                        for a,b in [co[0],co[j],co[j+1]]:
                            height,col,_=sample(a,b);h.append(pt(a,height,b));colors.append(col)
                        normal=unit(np.cross(h[1]-h[0],h[2]-h[0]))
                        if abs(normal[1])<.0001:continue
                        if normal[1]<0:h=h[::-1];colors=colors[::-1];normal=-normal
                        B.face(h,colors,normal=normal); B.ground.extend([h[0].tolist(),h[2].tolist(),h[1].tolist()])
        rng=random.Random(832+k)
        def pebble(q,size,magnitude):
            scale=size*rng.uniform(.45,.66);turn=rng.random()*math.tau
            axis=v(math.cos(turn),0,math.sin(turn));other=v(-axis[2],0,axis[0])
            ring=[];n=rng.randint(6,8);factor=[rng.uniform(.78,1.15) for i in range(n)];jitter=[rng.uniform(-.09,.09) for i in range(n)]
            for height,rf in [(-.028,1.),(.20,.91),(.43,.57)]:
                ring.append([q+axis*(size*math.cos(i*math.tau/n+jitter[i])*rf*factor[i])+other*(scale*math.sin(i*math.tau/n+jitter[i])*rf)+UP*(size*height*(.9+.17*factor[i])) for i in range(n)])
            base=rng.choice(['81837B','9A9985','9E9987','747C75','A59B85'])
            for layer in range(2):
                for i in range(n):
                    a=(i+1)%n;points=[ring[layer][a],ring[layer][i],ring[layer+1][i],ring[layer+1][a]]
                    B.face(points,mix(base,'C9BB9D',rng.uniform(.10,.33)))
            B.face(ring[2][::-1],mix(base,'B6B39A',.52),normal=UP)
            if magnitude>0.5:
                # Rock cap follows the ground collision, including its sloped sides.
                for i in range(n):
                    a=(i+1)%n
                    for p in [[ring[1][i],ring[2][a],ring[2][i]],[ring[1][i],ring[1][a],ring[2][a]],[ring[2][i],q+UP*size*.45,ring[2][a]],[ring[0][i],ring[1][a],ring[1][i]],[ring[0][i],ring[0][a],ring[1][a]]]:
                        if np.cross(p[1]-p[0],p[2]-p[0])[1]>0:p=p[::-1]
                        B.ground.extend([a.tolist() for a in p])
        def grass(q,r,h,kind):
            palette=[['667E65','809C73','C8BC7F'],['6E927B','86AB8B','BBC48D'],['777B65','9F9A74','CCC28F'],['6A776E','9A8997','B1A4AB']]
            c=palette[kind];n=13 if kind in [1,3] else 9
            for j in range(n):
                a=j*2.39996+rng.uniform(-.4,.4);length=h*rng.uniform(.62,1.35);spread=r*rng.uniform(.8,1.34)
                axis=v(math.cos(a),0,math.sin(a));w=unit(np.cross(axis,UP))*r*rng.uniform(.06,.13)
                start=q+axis*r*rng.uniform(.05,.4);elbow=start+axis*(spread*.4)+UP*(length*.78);tip=start+axis*spread+UP*length
                B.face([start-w*.42,start+w*.42,elbow+w,elbow-w],c[0])
                B.face([start+w*.42,start-w*.42,elbow-w,elbow+w],c[1])
                B.face([elbow-w,elbow+w,tip],c[1]);B.face([elbow+w,elbow-w,tip],c[2])
                if j%4==0 and kind in [0,2,3]:
                    flower=elbow+axis*.03+UP*(length*.33)
                    width=w*1.10
                    B.face([elbow-width*.46,elbow+width*.46,flower+width,flower+UP*.08,flower-width],c[2] if kind!=3 else 'B5899C')
                    B.face([elbow+width*.46,elbow-width*.46,flower-width,flower+UP*.08,flower+width],c[2] if kind!=3 else 'A8809D')
        # Repeated species occupy contiguous drifts whose density depends on the bank.
        # Broad sweeps, rocky fans and accents read at balcony height.
        placed={'rock_groups':0,'grass_clumps':0}
        for j in range(1800):
            x=rng.uniform(left,right);z=rng.uniform(-335,-304)
            if not area.contains(Point(x,z)) or boundary.exterior.distance(Point(x,z))<.85:continue
            h,col,d=sample(x,z);a=abs(d);q=pt(x,h,z);channel=wet(x)
            if a<channel+.35:
                if rng.random()<.48:
                    size=rng.uniform(.07,.32) if rng.random()>.13 else rng.uniform(.45,.92)
                    pebble(q,size,size);placed['rock_groups']+=1
            else:
                formation=.5+.49*math.sin(x*.20+d*.69+.75*math.sin(x*.27))*math.cos(.24*d+.78)
                if formation<.36 or (a>8 and rng.random()<.72) or rng.random()<(1-formation)*.88:continue
                kind=(1 if d<0 else 0) if a<4.1 else (2 if math.sin(x*.15+z*.27)>.04 else 3)
                size=.24+formation*.42;high=(.58+.44*formation)*(1. if kind in [0,2] else .73)
                grass(q,size,high,kind);placed['grass_clumps']+=1
        B.provenance=dict(wing='C',floor='1F; upper storey prospect',source='L-2 rain garden',landscape_area_m2=round(area.area,3),range_m=[round(area.bounds[0],2),round(area.bounds[2],2)],objects=placed,
              support='Existing ground y=-0.02 surveyed in Godot. Planting outside all navigation/venue footprints; formed terrain shares visible geometry with collision.')
        groups.append(B.write())
    return groups
