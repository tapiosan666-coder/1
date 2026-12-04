"""Survey candidates in the tenant's real sales polygon. Frontages and doors stay open."""
import json, math, sys
from pathlib import Path
from shapely.geometry import Point, Polygon
from collections import defaultdict
ROOT=Path(__file__).resolve().parents[3]
def read(path):return json.loads((ROOT/path).read_text())
def write(path, rows):Path(path).write_text(json.dumps(rows,ensure_ascii=False,separators=(',',':')))
def walls():
    stores=read('source/v37/departments.json')
    out=[]
    for shop in stores:
        name=shop['id'];cat=shop['category']
        anchor=shop['area']>=1000 or name=='A1F-051'
        entry=Point(shop['entry'])
        seg=[]
        for shape in shop['plots']:
            poly=Polygon(shape[0],shape[1:]).buffer(0)
            for ring in shape:
                for a,b in zip(ring,ring[1:]+[ring[0]]):
                    dx,dz=b[0]-a[0],b[1]-a[1];length=math.hypot(dx,dz)
                    if length<3.6:continue
                    u,v=dx/length,dz/length;n=(-v,u)
                    mid=((a[0]+b[0])/2,(a[1]+b[1])/2)
                    if not poly.contains(Point(mid[0]+n[0]*.35,mid[1]+n[1]*.35)):n=(-n[0],-n[1])
                    count=max(1,int((length-.5)/(5 if anchor else 4.6)))
                    width=min(5.8,(length-.45)/count)
                    for j in range(count):
                        t=(j+.5)/count
                        x,z=a[0]+dx*t,a[1]+dz*t
                        if Point(x,z).distance(entry)<max(4.2,width):continue
                        if not poly.contains(Point(x+n[0]*1.1,z+n[1]*1.1)):continue
                        seg.append([round(x,3),round(z,3),round(math.atan2(n[0],n[1]),5),round(width-.045,3),j])
        out.append(dict(id=name,wing=shop['wing'],floor=shop['floor'],y=shop['y'],walls=seg))
    return out
if __name__=='__main__':write(sys.argv[1],walls())
