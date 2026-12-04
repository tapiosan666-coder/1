"""Reserve side bays at the six outlet buildings. Do not occupy an identity or a through route."""
import json,math,sys
from pathlib import Path
from shapely.geometry import LineString,Point,Polygon,box
from shapely.ops import unary_union
from shapely import affinity,STRtree
root=Path(__file__).resolve().parents[3]
read=lambda path:json.loads((root/path).read_text())
brands=read('source/v17/brands.json');ids=read('source/gameplay/identity-sites.json')
refs=read('source/v30/navigation/index.json'); shops=read('source/v37/departments.json')
records=[]
for f,y in [('2F',5.525),('3F',10.875),('RF',16.4)]:
    polygons=read(refs['normal-C-'+f][6:]);walk=unary_union([Polygon(g[0],g[1:]).buffer(0) for g in polygons['walk_polygons']])
    area=ids['areas']['C-'+f]
    avoid=[LineString([(x,z),(x+dx,z+dz)]).buffer(.73) for x,_,z,dx,dz,*_ in ids['records'][area['start']:area['start']+area['count']]]
    for rec in read('source/v30/main-routes.json'):
        if rec['wing']=='C' and rec['floor']==f:avoid.append(LineString([(p[0],p[-1]) for p in rec['points']]).buffer(1.40))
    for s in shops:
        if s['wing']=='C' and s['floor']==f:avoid.append(Point(*s['entry']).buffer(3.6))
    ts=STRtree(avoid)
    for block in ['CW','CNW','CNE','CE','CSE','CSW']:
        if block==('CSW' if f=='RF' else 'CSE'):continue
        opt=[]
        for r in brands:
            if r['wing']!='C' or r['floor']!=f or r['store_id'].split('-')[1]!=block:continue
            x,_,z=r['sign_position'];nx,nz=r['normal'];tx,tz=nz,-nx;angle=math.atan2(nx,nz)
            for u in [-8.4,-6.0,6.0,8.4,-11.15,11.15]:
                for dep in [4.78,5.12,4.36,5.57,3.62]:
                    xx=x+u*tx+dep*nx;zz=z+u*tz+dep*nz;w=3.5;d=1.20
                    bound=affinity.translate(affinity.rotate(box(-w/2,-d/2,w/2,d/2),-angle,origin=(0,0),use_radians=True),xx,zz)
                    if not walk.covers(bound.buffer(.075)) or len(ts.query(bound,predicate='intersects')):continue
                    # Face the pedestrian route and leave the supported landward aisle alongside.
                    opt.append(dict(x=xx,y=y,z=zz,yaw=angle+math.pi,store=r['store_id'],w=w,d=d))
        if opt:records.append(dict(id=f+'_'+block,options=opt))
Path(sys.argv[1]).write_text(json.dumps(records,separators=(',',':')))
