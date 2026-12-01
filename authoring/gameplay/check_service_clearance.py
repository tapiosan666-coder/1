"""Intersect the authored person capsule/track with the actual v39 oriented service furniture."""
import json
from pathlib import Path
from shapely.geometry import LineString, Point, box
from shapely.affinity import rotate, translate
from shapely.strtree import STRtree

BASE=Path(__file__).resolve().parents[2]
def hazards():
    read=lambda name: json.loads((BASE/"source/v39retail"/name).read_text())
    geoms={}
    programs=read("service-solids.json")
    for site in read("stations.json"):
        if site["kind"] != "floor":
            continue
        sx=site["width"]/site["base_width"]; sz=site["depth"]/site["base_depth"]
        p=site["p"]; entries=geoms.setdefault(site["wing"]+"-"+site["floor"],[])
        for x,y,z,w,h,d in programs[site["program"]]:
            if y+h*.5<.06 or y-h*.5>1.75: continue
            t=box((x-w*.5)*sx,(z-d*.5)*sz,(x+w*.5)*sx,(z+d*.5)*sz)
            entries.append(translate(rotate(t,-site["yaw"],origin=(0,0),use_radians=True),p[0],p[2]))
    return {level:STRtree(solids) for level,solids in geoms.items()}
def lane(row):
    x,y,z,dx,dz,*_=row
    return LineString([(x,z),(x+dx,z+dz)]) if dx or dz else Point(x,z)
def blocked(row,tree):
    return len(tree.query(lane(row),predicate="dwithin",distance=.36))>0
if __name__=="__main__":
    model=json.loads((BASE/"source/gameplay/identity-sites.json").read_text())
    trees=hazards()
    result={}
    for level,region in model["areas"].items():
        if level not in trees:continue
        ids=[i for i in range(region["start"],region["start"]+region["count"]) if blocked(model["records"][i],trees[level])]
        if ids:result[level]=ids
    print(json.dumps(result))
