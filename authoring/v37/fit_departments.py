"""Fit actual room-sized collections to the audited sales plans (metres).
Run from the project using Python, Shapely 2, Pillow and the zstd CLI.
"""
import json
import math
import sys
import zlib
from collections import defaultdict, Counter
from pathlib import Path
from shapely.geometry import Point, LineString, shape
from shapely import STRtree
from shapely.prepared import prep
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "authoring/v36/retail"))
from lay_out import read, border_edges, rect, world_line

CATEGORIES = {
    "apparel": ("wardrobe", "FORM", "KNIT", "TAILOR"),
    "shoes": ("steps", "WALK", "LEATHER", "STUDIO"),
    "beauty": ("tester", "COLOUR", "SKIN", "SCENT"),
    "book": ("library", "FICTION", "DESIGN", "JOURNAL"),
    "food": ("market", "ORCHARD", "BAKERY", "PANTRY"),
    "cafe": ("coffee", "ROAST", "PATISSERIE", "BREW"),
    "restaurant": ("dining", "TABLE", "SEASON", "KITCHEN"),
    "home": ("homeware", "CERAMICS", "TEXTILES", "TABLE"),
    "electronics": ("devices", "AUDIO", "DISPLAY", "DIGITAL"),
    "sports": ("outfit", "TRAIL", "CAMP", "FIELD"),
    "service": ("desk", "WELCOME", "CONSULT", "SERVICE"),
    "arcade": ("arcade", "RHYTHM", "PLAY", "MULTIPLAYER"),
    "toy": ("play", "BUILD", "MODELS", "PLAY"),
    "music": ("records", "VINYL", "LISTEN", "STRINGS"),
    "pharmacy": ("tester", "DAILY", "CARE", "WELLNESS"),
    "furniture": ("living", "LOUNGE", "MATERIALS", "LIGHT"),
    "garden": ("garden", "LEAVES", "GROW", "SPECIMEN"),
    "accessories": ("jewels", "STONES", "FINE", "EDITIONS"),
    "cinema": ("cinema", "FEATURE", "MATINEE", "STILLS"),
    "stationery": ("paper", "PAPER", "INK", "STUDIO"),
    "gallery": ("gallery", "PRINTS", "OBJECTS", "EXHIBITION"),
    "optics": ("jewels", "LENSES", "FRAMES", "FITTING"),
    "mobile": ("devices", "MOBILE", "AUDIO", "CONNECT"),
}
def obb(p, yaw, w, d, clearance=0):
    return rect(p[0],p[-1],math.cos(yaw),-math.sin(yaw),math.sin(yaw),math.cos(yaw),w+2*clearance,d+2*clearance)
def valid_plots(plots):
    from shapely.geometry import Polygon
    # A zero-width seam can collapse to a point after converting the source
    # survey to millimetres. It has no floor or shop ownership at runtime.
    return [rings for rings in plots if Polygon(rings[0], rings[1:]).area > .0001]

def fit():
    plan = read("source/v294/retail-plan.json.zst")
    old = {s["id"]:s for s in read("source/v36/store-studios.json")}
    blocks = defaultdict(list)
    for f in plan["fixtures"]:
        if f.get("footprint"): blocks[f["store_id"]].append(shape(f["footprint"]).buffer(.22))
    for s in read("source/v32/sales-design.json")["stores"]:
        blocks[s["id"]].append(shape(s["protected"]).buffer(.20))
        for f in s["placements"]: blocks[s["id"]].append(shape(f["footprint"]).buffer(.23))
    for s in old.values():
        for f in s["placements"]: blocks[s["id"]].append(obb(f["p"],f["yaw"],f["width"],1.05,.25))
    for file in ["dining-programs","anchor-programs"]:
        d=read("source/v36/"+file+".json")
        for s in d["rooms"]:
            for f in s["placements"]:
                for b in d["models"][f["program"]]["solids"]:
                    dx,_,dz=b["p"]; a=f["yaw"]; x,y,z=f["p"]
                    v=[x+math.cos(a)*dx+math.sin(a)*dz,z-math.sin(a)*dx+math.cos(a)*dz]
                    blocks[s["id"]].append(obb(v,a+b["yaw"],b["size"][0],b["size"][2],.35))
    for route in read("authoring/v36/audit/shop-routes.json"):
        pts=world_line(route["points"])
        if len(pts)>1:blocks[route["id"]].append(LineString(pts).buffer(.83))
    for route in read("source/v21/store-walk-routes.json"):
        pts=world_line(route["points"])
        if len(pts)>1: blocks[route["store_id"]].append(LineString(pts).buffer(.78))
    people=defaultdict(list)
    for npc in read("source/v19/shoppers.json")["people"]:
        pts=[(npc[k][0],npc[k][-1]) for k in ("p","seat_point","home_point","stand_point") if k in npc]
        for k in ("route","path"):
            if npc.get(k):pts+=world_line(npc[k])
        if pts:people[npc["wing"],npc["floor"]].append((LineString(pts) if len(pts)>1 else Point(pts[0])).buffer(1.1))
    halls=read("assets/v30/world/context.json")["manifest"]["escalators"]
    stores=[]
    for store in plan["stores"]:
        sid=store["id"]; seed=zlib.crc32((sid+store["brand"]).encode())
        geom=shape(store["sales_world"]).buffer(0); safe=prep(geom.buffer(-.07)); ent=Point(store["entry_world"])
        y=store["height"]; banned=blocks[sid]+people[store["wing"],store["floor"]]
        banned += [ent.buffer(2.15),shape(store["protected_aisles_world"]).buffer(.18)]
        if store.get("backroom_world"): banned.append(shape(store["backroom_world"]).buffer(.30))
        # Reserve the theatre shop and other hand-built architectural feature rooms.
        if sid in ('A1F-051','B1-022'):banned.append(ent.buffer(12.))
        for es in halls:
            if y<es["low_y"]-1 or y>es["low_y"]+es["rise_m"]+1:continue
            x,_,z=es['c'];nx,nz=es['u']; length=es["run_m"]/2+3.7
            banned.append(LineString([(x-nx*length,z-nz*length),(x+nx*length,z+nz*length)]).buffer(1.9))
        exclusions=STRtree(banned); candidates=[]
        for a,b,length in border_edges(geom):
            tx=(b[0]-a[0])/length; tz=(b[1]-a[1])/length
            nx,nz=-tz,tx
            mid=Point((a[0]+b[0])*.5+nx*.14,(a[1]+b[1])*.5+nz*.14)
            if not geom.covers(mid):nx,nz=-nx,-nz
            count=max(1,int(length/2.5))
            for i in range(count):
                t=(i+.5)/count
                for setback in (.95,2.25,4.6,7.5):
                    x=a[0]+(b[0]-a[0])*t+nx*setback; z=a[1]+(b[1]-a[1])*t+nz*setback
                    yaw=math.atan2(nx,nz)
                    for w in (4.6,3.25,2.12):
                        d=1.20 if w>3 else .94
                        envelope=rect(x,z,tx,tz,nx,nz,w+.55,d+.35,1.0)
                        if safe.covers(envelope) and len(exclusions.query(envelope,predicate="intersects"))==0:
                            candidates.append((x,z,yaw,w,d,ent.distance(Point(x,z)),envelope))
                            break
        picks=[]; target=min(14, max(1,1+int(math.sqrt(geom.area)/6)))
        for k in range(target):
            allowed=[c for c in candidates if all(c[-1].distance(q[-1])>2.15 for q in picks)]
            if not allowed:break
            if k==0: score=lambda c: -abs(c[5]-6)+c[3]*.8
            else:score=lambda c:min(math.dist(c[:2],q[:2]) for q in picks)*.65+c[3]*1.7-min(c[5],110)*.045
            picks.append(max(allowed,key=score))
        sites=[[round(x,3),round(z,3),round(yaw,5),w,d,(seed+i)%3] for i,(x,z,yaw,w,d,dist,env) in enumerate(picks)]
        # Actual clear customer spine for the inlaid floor runner. Clip against sales and staff walls.
        clipped=shape(store["protected_aisles_world"]).intersection(geom.buffer(-.22))
        route=world_line(store.get("main_route_world",[])); stripe=[]
        if len(route)>1:
            line=LineString(route)
            if not line.is_empty:
                from shapely.ops import substring
                part=substring(line,min(1.45,line.length),min(line.length,32. if geom.area>800 else 15.))
                if part.geom_type=="LineString":
                    ribbon=part.buffer(min(1.05,max(.48,geom.area**.5*.035)),cap_style="flat",join_style="bevel").intersection(clipped)
                    if not ribbon.is_empty:
                        import shapely
                        for tri in shapely.constrained_delaunay_triangles(ribbon).geoms:
                            pts=list(tri.exterior.coords)[:3]
                            if tri.area>.0005:stripe.append([[round(x,4),round(z,4)] for x,z in pts])
        stores.append(dict(id=sid,brand=store["brand"],wing=store["wing"],floor=store["floor"],category=store["category"],sector=store["original_category"],area=round(geom.area,1),y=y,
                           entry=store["entry_world"],seed=seed%65521,concept=(seed//11)%4,sites=sites,ribbon=stripe,
                           # Geometric containment for the exploration journal.
                           plots=valid_plots([[[[round(x,3),round(z,3)] for x,z in ring.coords] for ring in [poly.exterior,*poly.interiors]]
                                  for poly in ([geom] if geom.geom_type=="Polygon" else geom.geoms) if poly.geom_type=="Polygon"])))
    (ROOT/"source/v37/departments.json").write_text(json.dumps(stores,separators=(",",":"),ensure_ascii=False))
    print("stores",len(stores),"rooms",sum(len(s['sites']) for s in stores),"with rooms",sum(bool(s['sites']) for s in stores),"with ribbons",sum(bool(s['ribbon']) for s in stores))
if __name__=="__main__":fit()
