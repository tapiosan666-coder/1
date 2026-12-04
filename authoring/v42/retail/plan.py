"""Survey free sale-space, service aisles and suitable architectural wall runs, in metres."""
from pathlib import Path
import math, json, sys, zlib
from shapely import STRtree, union_all
from shapely.geometry import Point, LineString, box, shape
from shapely.prepared import prep
ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/'authoring/v40/density/retail'))
from layout import exclusions,obb,read

def candidates(row, footprints, people, programs, specials):
    geom=shape(row['sales_world']).buffer(0)
    entry=Point(row['entry_world'])
    safe=geom.buffer(-.075)
    memo=prep(safe)
    route=shape(row['protected_aisles_world']).buffer(.18)
    reserved=footprints[row['id']]+[entry.buffer(2.45),route]
    if row.get('backroom_world'):reserved.append(shape(row['backroom_world']).buffer(.36))
    ptrees=people[row['wing']+'-'+row['floor']]
    tree=STRtree(ptrees)
    reserved.extend(ptrees[int(i)] for i in tree.query(geom.buffer(1.2),predicate='intersects'))
    # Buffer on top of older fixture setbacks creates usable stocking & browsing lanes.
    blockers=STRtree(reserved)
    def clear(q):return memo.covers(q) and not len(blockers.query(q,predicate='intersects'))
    rect=geom.minimum_rotated_rectangle
    edge=list(rect.exterior.coords)
    dims=sorted((math.dist(a,b),math.atan2(b[0]-a[0],b[1]-a[1])) for a,b in zip(edge,edge[1:]))
    baseline=dims[-1][1]
    seed=programs[row['id']]['seed']
    floor_candidates=[];walls=[]
    for part in getattr(geom,'geoms',[geom]):
        poly=list(part.exterior.coords)
        for a,b in zip(poly,poly[1:]):
            length=math.dist(a,b)
            if length<1.8:continue
            dx,dz=(b[0]-a[0])/length,(b[1]-a[1])/length
            nx,nz=-dz,dx
            if not geom.covers(Point((a[0]+b[0])/2+nx*.10,(a[1]+b[1])/2+nz*.10)):nx,nz=-nx,-nz
            for j in range(max(1,int(length/2.28))):
                t=(j+.5)*length/max(1,int(length/2.28))
                w=min(4.0,t*1.92,(length-t)*1.92)
                if w<1.60:continue
                x,z=a[0]+dx*t+nx*.38,a[1]+dz*t+nz*.38
                if not memo.covers(obb([x,z],math.atan2(nx,nz),w-.025,.46)):continue
                stand=Point(x+nx*1.22,z+nz*1.22)
                if not geom.covers(stand):continue
                facing=((entry.x-x)*nx+(entry.y-z)*nz)/max(1,entry.distance(Point(x,z)))
                walls.append((3.3*w+6*facing-abs(10.-stand.distance(entry))*.115,[round(x,3),round(z,3),round(math.atan2(nx,nz),5),round(w,3),.44]))
    floor_quota=max(1,min(14,1+int(geom.area/670))) if row['id'] in specials or geom.area>=400 else 1
    # Tested points are on a staggered survey grid only. Final placements are selected by
    # a sightline/composition score, then de-clustered relative to each other.
    x0,z0,x1,z1=geom.bounds
    pitch=max(1.35,min(3.7, math.sqrt(geom.area/300)))
    for iz in range(math.ceil((z1-z0)/pitch)):
        z=z0+(iz+.5)*pitch
        for ix in range(math.ceil((x1-x0)/pitch)):
            x=x0+(ix+.3+.39*(iz%2))*pitch
            point=Point(x,z)
            if not memo.covers(point) or len(blockers.query(point,predicate='intersects')):continue
            dist=point.distance(entry)
            if dist<2.65:continue
            facings=[baseline,baseline+math.pi/2]
            for yaw in facings:
                nx,nz=math.sin(yaw),math.cos(yaw)
                if (entry.x-x)*nx+(entry.y-z)*nz<0:
                    yaw+=math.pi; nx,nz=-nx,-nz
                for w,d in ((3.64,1.40),(2.68,1.08),(1.82,.81)):
                    if not clear(obb([x,z],yaw,w+.68,d+.62)):continue
                    browse=[x+nx*(d/2+.72),z+nz*(d/2+.72)]
                    if not clear(obb(browse,yaw,1.24,1.0)):continue
                    sight=geom.buffer(.08).covers(LineString([[entry.x,entry.y],browse]))
                    score=1.5*w+4*int(sight)-abs(7.0-dist)*.12+min(1.1,geom.boundary.distance(point))-.004*(abs(ix-iz)%5)
                    floor_candidates.append((score,[round(x,3),round(z,3),round(yaw,5),w,d]))
                    break
    def select(options,limit,radius):
        if not options:return []
        selected=[]
        remain=sorted(options,key=lambda r:-r[0]);selected.append(remain[0][1])
        while len(selected)<limit:
            choices=[(score+min(24.,min(math.dist(p[:2],q[:2]) for q in selected))*.16,p) for score,p in remain if all(math.dist(p[:2],q[:2])>radius for q in selected)]
            if not choices:break
            _,site=max(choices,key=lambda r:r[0]);selected.append(site)
        return selected
    p=programs[row['id']]
    return dict(id=row['id'],wing=row['wing'],floor=row['floor'],y=p['y'],brand=p['brand'],category=p['category'],sector=p['sector'],area=p['area'],seed=seed,entry=[entry.x,entry.y],quota=floor_quota, floor_sites=select(floor_candidates, max(15,3*floor_quota),1.25),wall_sites=select(walls,max(18,2*floor_quota),1.4), aisle_m2=round(route.intersection(geom).area,2))
def build(dest):
 rows,blocked,people=exclusions();d={r['id']:r for r in read('source/v37/departments.json')}
 anchors=set(r['id'] for r in read('source/v36/anchor-programs.json')['rooms'])
 res=[candidates(row,blocked,people,d,anchors) for row in rows]
 Path(dest).write_text(json.dumps(res,ensure_ascii=False,separators=(',',':')))
 print('stores',len(res),'ground candidates',sum(len(r['floor_sites']) for r in res),'wall candidates',sum(len(r['wall_sites']) for r in res),flush=True)
if __name__=='__main__':build(sys.argv[1])
