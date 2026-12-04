"""Build signed destination candidates from the shipping retail ledger (world metres)."""
import json, math, sys, zstandard
from pathlib import Path

root = Path(__file__).resolve().parents[3]
def read(path):
    return json.loads((root/path).read_bytes())
data = (root/"source/v25/retail-plan.json.zst").read_bytes()
shops = json.loads(zstandard.decompress(data[8:]))["stores"]
corrected = {r["store_id"]:r["effective_entry_world"] for r in read("source/v22/effective-entries.json")}
directions = read("source/v22/store-directions.json")
floors = {}
for shop in shops:
    name = shop["id"]; direction=directions[name]
    x,z = corrected.get(name,shop["entry_world"])
    # Source direction points into the shop. Each trip stops near its display
    # jamb or just inside, leaving the actual door center open.
    d = [direction[0],direction[2]]
    entry = [round(x,3),shop["height"],round(z,3)]
    floors.setdefault(shop["wing"]+"-"+shop["floor"],[]).append(
        dict(id=name, brand=shop["brand"], entry=entry, direction=d, kind="shop"))
for r in read("authoring/v42/commons/installations.json"):
    if r["program"] not in ("reading","market","stage","event","terrace","nature","dining") and (r["wing"],r["floor"]) not in (("B","B1"),("B","RF"),("C","RF")): continue
    k = r["wing"]+"-"+r["floor"]
    if k not in ("B-B1","B-RF","C-RF") and len([x for x in floors.get(k,[]) if x["kind"]=="commons"])>=5:continue
    p=r["stand"]
    d=[math.sin(r["yaw"]),math.cos(r["yaw"])]
    floors.setdefault(k,[]).append(dict(id=r["id"],brand=r["program"],entry=p,direction=d,kind="commons"))
# B service levels have few formal tenancy IDs. Their actual food counters,
# roof gardens and information points are valid destinations in their own right.
visits=read("assets/v42/life/visits.json")
for rows in visits["sectors"].values():
    for r in rows:
        for wing,level in (("B","B1"),("B","RF"),("C","RF")):
            if not r[0].startswith((wing+"-"+level+"-",wing+"_"+level+"_",wing+level+"-")) or r[1] not in ("browse","order","guide"):continue
            group=floors[wing+"-"+level]
            if any(math.dist(r[4],x["entry"])<4.0 for x in group):continue
            x,y,z=r[4]; dx,dz=-math.sin(r[5]),-math.cos(r[5])
            group.append(dict(id=r[0], brand=r[1],entry=[x,y,z],direction=[dx,dz],kind="commons"))
Path(sys.argv[1]).write_text(json.dumps(floors,separators=(",",":")))
