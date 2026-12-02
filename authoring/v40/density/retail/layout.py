"""Locate customer-facing product showcases inside the real tenant polygons."""
import json
import math
import sys
from collections import defaultdict
from pathlib import Path

from shapely import STRtree
from shapely.geometry import LineString, Point, shape
from shapely.prepared import prep

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "authoring/v37"))
from fit_departments import obb, read, world_line


def exclusions():
    fixtures = defaultdict(list)
    store_data = read("source/v294/retail-plan.json.zst")
    for item in store_data["fixtures"]:
        if item.get("footprint"):
            fixtures[item["store_id"]].append(shape(item["footprint"]).buffer(.27))
    for row in read("source/v32/sales-design.json")["stores"]:
        destination = fixtures[row["id"]]
        destination.append(shape(row["protected"]).buffer(.20))
        destination.extend(shape(p["footprint"]).buffer(.3) for p in row["placements"])
    for row in read("source/v36/store-studios.json"):
        for p in row["placements"]:
            fixtures[row["id"]].append(obb(p["p"],p["yaw"],p["width"],1.05,.35))
    for source in ("dining-programs", "anchor-programs"):
        rooms = read(f"source/v36/{source}.json")
        for room in rooms["rooms"]:
            for p in room["placements"]:
                yaw=p["yaw"]; x,_,z=p["p"]
                for item in rooms["models"][p["program"]]["solids"]:
                    dx,_,dz=item["p"]
                    pos=[x+math.cos(yaw)*dx+math.sin(yaw)*dz,z-math.sin(yaw)*dx+math.cos(yaw)*dz]
                    fixtures[room["id"]].append(obb(pos, yaw+item["yaw"],item["size"][0],item["size"][2],.3))
    for source,field in (("source/v37/departments.json","sites"),("source/v38/room-plan.json","suites")):
        for row in read(source):
            for x,z,yaw,w,d,*_ in row[field]:
                fixtures[row["id"]].append(obb([x,z],yaw,w,d,.26))
    for row in read("source/v39retail/stations.json"):
        fixtures[row["id"]].extend((obb(row["p"],row["yaw"],row["width"],row["depth"],.42),Point(*world_line([row["stand"]])[0]).buffer(.83)))
    for source,field in (("authoring/v36/audit/shop-routes.json","id"),("source/v21/store-walk-routes.json","store_id")):
        for row in read(source):
            pts=world_line(row["points"])
            if len(pts)>1: fixtures[row[field]].append(LineString(pts).buffer(.95))
    for sid,_,p,n in read("source/v37/wall-bays.json"):
        fixtures[sid].append(obb([p[0]+.23*n[0],p[2]+.23*n[1]],math.atan2(*n),1.65,.52,.25))
    for row in read("source/v36/wall-editions.json"):
        x,_,z=row["p"];nx,nz=row["normal"]
        fixtures[row["id"]].append(obb([x+.14*nx,z+.14*nz],math.atan2(nx,nz),row["width"],.28,.22))
    people=defaultdict(list)
    for shopper in read("source/v19/shoppers.json")["people"]:
        group=people[shopper["wing"]+"-"+shopper["floor"]]
        for field in ("p","seat_point","home_point","stand_point"):
            if field in shopper: group.append(Point(shopper[field][0],shopper[field][-1]).buffer(1.05))
        for field in ("path","route"):
            pts=world_line(shopper.get(field,[]))
            if len(pts)>1: group.append(LineString(pts).buffer(1.06))
    population=read("source/gameplay/identity-sites.json")
    for key, area in population["areas"].items():
        for r in population["records"][area["start"]:area["start"]+area["count"]]:
            x,_,z,dx,dz=r[:5]
            lane=LineString([(x,z),(x+dx,z+dz)]) if dx or dz else Point(x,z)
            people[key].append(lane.buffer(.87))
    return store_data["stores"],fixtures,people


def build(out):
    rows,fixtures,people=exclusions()
    plans={r["id"]:r for r in read("source/v37/departments.json")}
    results=[]
    for shop in rows:
        sid=shop["id"]; d=plans[sid]; wing,floor=d["wing"],d["floor"]
        surface=shape(shop["sales_world"]).buffer(0)
        entry=Point(shop["entry_world"])
        keep=fixtures[sid]+people[wing+"-"+floor]+[entry.buffer(2.5),shape(shop["protected_aisles_world"]).buffer(.13)]
        if shop.get("backroom_world"):keep.append(shape(shop["backroom_world"]).buffer(.35))
        blocked=STRtree(keep); interior=prep(surface.buffer(-.09))
        candidates=[]
        for part in getattr(surface,"geoms",[surface]):
            if not hasattr(part,"exterior"):continue
            ring=list(part.exterior.coords)
            for (ax,az),(bx,bz) in zip(ring,ring[1:]):
                length=math.hypot(bx-ax,bz-az)
                if length<1.52:continue
                tx,tz=(bx-ax)/length,(bz-az)/length
                nx,nz=-tz,tx
                if not surface.covers(Point((ax+bx)/2+.07*nx,(az+bz)/2+.07*nz)): nx,nz=-nx,-nz
                yaw=math.atan2(nx,nz)
                steps=math.ceil(length/1.2)
                for step in range(steps):
                    t=(step+.5)*length/steps
                    for w,dep in ((2.64,.70),(1.80,.62),(1.20,.50)):
                        if min(t,length-t)<w*.5+.15:continue
                        x=ax+t*tx+nx*(dep*.5+.35);z=az+t*tz+nz*(dep*.5+.35)
                        foot=obb([x,z],yaw,w+.05,dep+.05)
                        stand=[x+nx*(dep*.5+.72),z+nz*(dep*.5+.72)]
                        access=obb(stand,yaw,min(1.05,w),1.12)
                        if not interior.covers(foot) or not interior.covers(access):continue
                        if len(blocked.query(foot,predicate="intersects")) or len(blocked.query(access,predicate="intersects")):continue
                        distance=math.hypot(entry.x-x,entry.y-z)
                        facing=((entry.x-x)*nx+(entry.y-z)*nz)/max(.001,distance)
                        # The face and the usable browsing side must be seen when arriving.
                        sight=surface.buffer(.18).covers(LineString([(entry.x,entry.y),stand]))
                        score=3.7*w+4.3*facing+3.5*int(sight)-abs(distance-8)*.13
                        candidates.append((score,[round(x,3),round(z,3),round(yaw,5),w,dep,round(distance,2), bool(sight),round(facing,3)]))
                        break
        unique=[]
        for _,site in sorted(candidates,key=lambda r:-r[0]):
            if any(math.dist(site[:2],other[:2])<2.3 for other in unique):continue
            unique.append(site)
            if len(unique)>=18:break
        results.append(dict(id=sid,brand=d["brand"],category=d["category"],wing=wing,floor=floor,y=d["y"],area=d["area"],seed=d["seed"],entry=d["entry"],sites=unique))
    out.write_text(json.dumps(results,ensure_ascii=False,separators=(",",":")))
    print("Candidate shops",sum(bool(s["sites"]) for s in results),"of",len(results),"wall bays",sum(len(s["sites"]) for s in results),flush=True)

if __name__=="__main__":
    build(Path(sys.argv[1]))
