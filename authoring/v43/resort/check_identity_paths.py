"""Check the game identity records' authored sweeps against low new architecture.

These planar capsule envelopes supplement the runtime Jolt elevation and actual walking tests.
A polygon on another floor or an overhead fascia does not obstruct a shopper.
"""
import json,sys,math
from pathlib import Path
from shapely import affinity, STRtree
from shapely.geometry import LineString,Point,Polygon,box
from shapely.ops import unary_union
base=Path(__file__).resolve().parents[3]
sites=json.loads((base/'source/gameplay/identity-sites.json').read_text())
works=json.loads((Path(sys.argv[1])/'works.json').read_text())
floor_y={'B1':-5.35,'1F':0.,'2F':5.525,'3F':10.875,'RF':16.4}
report={'radius_m':.37,'ids_in_game':len(sites['records']),'c_records':{},'works_tested':0,'conflicts':[]}
trees={}
for layer in floor_y:
    entry=sites['areas']['C-'+layer]
    data=sites['records'][entry['start']:entry['start']+entry['count']]
    trees[layer]=(entry['start'],STRtree([LineString([(x,z),(x+dx,z+dz)]) if dx or dz else Point(x,z) for x,_,z,dx,dz,*_ in data]))
    report['c_records'][layer]=entry['count']
for w in works:
    x,y,z=w['pos'];layer=min(floor_y,key=lambda l:abs(y-floor_y[l]))
    shapes=[box(xx-ww/2,zz-dd/2,xx+ww/2,zz+dd/2) for xx,yy,zz,ww,hh,dd in w['boxes'] if yy-hh/2<1.68]
    shapes.extend(Point(xx,zz).buffer(r) for xx,yy,zz,r,h in w['round'] if yy-h/2<1.68)
    # Include the cast fountain and belvedere rails. A horizontal deck is a supported walk.
    for i in range(0,len(w['ground']),3):
        tri=w['ground'][i:i+3]
        if max(p[1] for p in tri)-min(p[1] for p in tri)<.08 or min(p[1] for p in tri)>1.68:continue
        pts=[(p[0],p[2]) for p in tri]
        p=Polygon(pts);shapes.append(p if p.area>.00001 else LineString(pts))
    if not shapes:continue
    report['works_tested']+=1;envelope=affinity.translate(affinity.rotate(unary_union(shapes),-w['yaw'],origin=(0,0),use_radians=True),x,z)
    start,tree=trees[layer]
    for i in tree.query(envelope,predicate='dwithin',distance=report['radius_m']):
        item=int(i)+start
        report['conflicts'].append(dict(asset=w['id'],record_index=item,clearance_m=round(envelope.distance(tree.geometries[i]),4)))
Path(sys.argv[2]).write_text(json.dumps(report,indent=1)+'\n')
print(json.dumps(report,separators=(',',':')))
