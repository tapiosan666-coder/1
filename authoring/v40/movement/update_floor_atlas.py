"""Reconcile the M-map floor polygons with visible/solid restoration triangles.

Run against the original v40 floor guide, the station-slab baker's surfaces.json
and the approved movement_es.json. Units before conversion are Godot metres.
Requires Shapely 2. No polygon clipping or extra file reads run during gameplay.
"""
import argparse
import json
from pathlib import Path
from shapely import Polygon, union_all, make_valid
from shapely.affinity import translate
from shapely.geometry import GeometryCollection


def polygons(g):
    if g.geom_type == "Polygon":
        if g.area > .00001:
            yield g
    elif hasattr(g, "geoms"):
        for child in g.geoms:
            yield from polygons(child)


def rings(p):
    return [[[round(x, 6), round(z, 6)] for x, z in ring.coords]
            for ring in [p.exterior, *p.interiors]]


def to_plan(areas):
    return translate(union_all(areas), -429, 46) if areas else GeometryCollection()


def cut(e, dimensions):
    ux, uz = e['u']
    cx, _, cz = e['c']
    a, b = dimensions['start'], e['run_m'] / 2 + dimensions['end_extra']
    w = dimensions['side']
    return Polygon([(cx+ux*s+uz*l, cz+uz*s-ux*l)
                    for s,l in [(a,-w),(b,-w),(b,w),(a,w)]])


def correct(entries, restored, apertures):
    original = [make_valid(Polygon(r[0],r[1:])) for r in entries if r]
    covered = union_all(original)
    addition = restored.difference(covered).difference(apertures)
    if addition.area < .00002 and covered.intersection(apertures).area < .00002:
        return entries
    result = []
    for coords, outline in zip(entries, original):
        if outline.intersection(apertures).area > .00002:
            result.extend(rings(p) for p in polygons(outline.difference(apertures)))
        else:
            result.append(coords)
    result.extend(rings(p) for p in polygons(addition))
    return result


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    for name in ["original","slabs","movement","output"]:
        parser.add_argument(name,type=Path)
    args=parser.parse_args()
    floors=json.loads(args.original.read_text())
    repairs=json.loads(args.slabs.read_text())
    design=json.loads(args.movement.read_text())
    project = Path(__file__).resolve().parents[3]
    retired = {r['id'] for r in json.loads((project/'source/v12/es-unbuilt-guards.json').read_text())
               if r.get('not_implemented')}
    for floor in floors:
        wing, height=floor["wing"],floor["height"]
        if wing not in ("A","B","C"):
            continue
        # These fenced proposals were formally retired; the public guide shows the
        # repaired lobby floor and the available lift/stair route at these points.
        floor['items'] = [i for i in floor['items'] if not (
            i['kind']=='エスカレーター' and not i['implemented'] and i['id'] in retired)]
        restored=to_plan([Polygon(t) for r in repairs if r["wing"]==wing and abs(r["y"]-height)<.005 for t in r["floor"]])
        apertures=to_plan([cut(row['after'],design['cut']) for row in design['moves']
                           if row['after'].get('wing','B')==wing and abs(row['after']['high_y']-height)<.005])
        if restored.is_empty and apertures.is_empty:
            continue
        for key in ["floor","public"]:
            floor[key]=correct(floor[key],restored,apertures)
    args.output.write_text(json.dumps(floors,ensure_ascii=False,separators=(',',':')))


if __name__=="__main__":
    main()
