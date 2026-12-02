"""Bake guard lines around planned switchback flights while keeping actual stair mouths clear."""
import json
from pathlib import Path
import sys
import zstandard
from shapely.geometry import LineString, Point, shape
from shapely.ops import unary_union


def run(project, destination):
    packed = (project / 'source/site-v11.json.zst').read_bytes()
    architecture = json.loads(zstandard.ZstdDecompressor().decompress(packed[8:]))
    result = []
    for core in architecture['devices']:
        levels = []
        for storey in core['floors']:
            index = storey['level']
            # Include the half-level landing. The slab alongside it belongs to the
            # full storey and is a different height on all intermediate landings.
            shape_at_level = unary_union([shape(storey['mid']), *map(shape, storey['flights'])])
            corners = list(shape_at_level.minimum_rotated_rectangle.exterior.coords)
            front = []
            for flight in core['flights']:
                if flight['from'] == index:
                    ramp = flight['ramps'][0]
                    front.append(Point(ramp['a']).buffer(ramp['width'] / 2 + .04))
                if flight['to'] == index:
                    ramp = flight['ramps'][-1]
                    front.append(Point(ramp['b']).buffer(ramp['width'] / 2 + .04))
            mouths = unary_union(front)
            rails = []
            for a,b in zip(corners,corners[1:]):
                line = LineString([a,b]).difference(mouths)
                pieces = line.geoms if line.geom_type=='MultiLineString' else [line]
                for piece in pieces:
                    if piece.is_empty or piece.length < .13: continue
                    rails.append([[round(x+429,4), round(z-46,4)] for x,z in (piece.coords[0],piece.coords[-1])])
            levels.append({'label':storey['label'],'y':storey['y'],'guards':rails})
        result.append({'id':core['id'],'landings':levels})
    destination.write_text(json.dumps(result,separators=(',',':')))


if __name__ == '__main__':
    run(Path(sys.argv[1]),Path(sys.argv[2]))
