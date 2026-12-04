"""Build the shipping spatial timetable from Godot's accepted full-height capsule sweeps."""
import json
import math
import sys
from collections import Counter, defaultdict
from pathlib import Path

ROOT=Path(__file__).resolve().parents[3]
COSTUMES={"serve":["cashier","barista"],"stock":["market","clerk"],"guide":["reader"],"eat":["diner"],
          "order":["jacket","visitor","linen"],"rest":["diner","visitor","atelier","harbor","field"],
          "browse":["jacket","visitor","linen","atelier","harbor","field"],
          "watch":["jacket","linen","atelier","field"],"talk":["jacket","visitor","linen","atelier","harbor","field"]}

def main():
    rows=json.loads(Path(sys.argv[1]).read_bytes())
    # Upholstery may sit a few cm above its simplified physics top. Finished
    # seat contacts use measured, posed garment extrema rather than hip height.
    visible_seats = {r["id"]:r["p"][1]+r["seat_height"]
                     for r in json.loads((ROOT/"assets/v42/gardens/visitor-seats.json").read_bytes())}
    if len(sys.argv)>3:
        visible_seats.update({r["id"]:r["p"][1]+r["seat_height"]
                              for r in json.loads(Path(sys.argv[3]).read_bytes()) if r["seat_height"] is not None})
    contact={"diner":.494,"visitor":.492,"atelier":.441,"field":.441,"harbor":.441}
    occupancy=[]
    for r in rows:
        opts=COSTUMES[r["role"]];model=opts[int(r["seed"])%len(opts)]
        if r["seat"]:
            solid=r["b"][1]+.48
            upholstery=visible_seats.get(r["id"],solid)
            if abs(solid-upholstery)>.075:
                upholstery=solid
            r["a"][1]=r["b"][1]=round(upholstery-contact.get(model,.490),4)
        occupancy.append([r["id"],r["role"],model,r["a"],r["b"],r["yaw"],int(r["seed"]),1 if r["fair"] else 0])
    sectors=defaultdict(list)
    for row in occupancy:
        x,_,z=row[4]
        sectors[f"{math.floor(x/32)},{math.floor(z/32)}"].append(row)
    catalog={"registered": len(occupancy), "cell_metres":32, "sectors":sectors}
    (ROOT/"assets/v42/life/visits.json").write_text(json.dumps(catalog,separators=(',',':')))
    if len(sys.argv)>2:
        def count(group):return dict(sorted(Counter(group).items()))
        stats={"registered":len(rows),"by_role":count(x["role"] for x in rows),
               "by_floor":count(x["wing"]+" "+x["floor"] for x in rows),"by_wardrobe":count(x[2] for x in occupancy),
               "real_seats":sum(x["seat"] for x in rows),"in_motion_schedules":sum(x["a"]!=x["b"] for x in rows),
               "at_fair":sum(x["fair"] for x in rows),"costumes":len(set(x[2] for x in occupancy))}
        Path(sys.argv[2]).write_text(json.dumps(stats,indent=2)+'\n')
    print(len(rows),'distinct residents; count of unique ids:',len(set(x[0] for x in occupancy)))
if __name__=="__main__":main()
