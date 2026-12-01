"""Re-triangulate only exactly coplanar opaque occluders, retaining apertures and winding.

Input and output directories contain world-space float32 triplets from occlusion_io.gd.
Requires NumPy and Shapely >= 2.1 (GEOS constrained Delaunay triangulation).
"""

import argparse
from concurrent.futures import ProcessPoolExecutor
from collections import defaultdict
import json
from pathlib import Path
import numpy as np
import shapely


def convert(job):
    source, destination = job
    original = np.fromfile(source, dtype='<f4').reshape(-1, 3, 3)
    if len(original) < 4:
        return source.stem, len(original), len(original), 0
    groups = defaultdict(list)
    untouched = []
    for idx, face in enumerate(original):
        constant = np.where((face[0] == face[1]) & (face[0] == face[2]))[0]
        if len(constant) != 1:
            untouched.append(face)
            continue
        axis = int(constant[0])
        u, v = (axis + 1) % 3, (axis + 2) % 3
        dx = face[1].astype(float)-face[0]
        dy = face[2].astype(float)-face[0]
        winding = np.sign(dx[u]*dy[v] - dx[v]*dy[u])
        if not winding:
            untouched.append(face)
            continue
        groups[(axis, face[0,axis], winding)].append(idx)
    result = list(untouched)
    accepted = 0
    for (axis, level, winding), ids in groups.items():
        existing = original[ids]
        if len(ids) < 4:
            result.extend(existing)
            continue
        u, v = (axis + 1) % 3, (axis + 2) % 3
        xy = existing[:,:,[u, v]].astype(float)
        old_area = shapely.union_all(shapely.polygons(xy))
        dissolved = shapely.simplify(old_area, 0)
        components = shapely.get_parts(shapely.constrained_delaunay_triangles(dissolved))
        if not len(components) or len(components)>=len(ids):
            result.extend(existing)
            continue
        # Quantize and check the geometry that Godot will actually receive.
        points = shapely.get_coordinates(components).reshape(-1,4,2)[:,:3,:].astype('<f4')
        reprojected = shapely.union_all(shapely.polygons(points.astype(float)))
        if not old_area.equals(reprojected):
            result.extend(existing)
            continue
        dx = points[:,1,:].astype(float)-points[:,0,:]
        dy = points[:,2,:].astype(float)-points[:,0,:]
        flip = (dx[:,0]*dy[:,1]-dx[:,1]*dy[:,0])*winding < 0
        points[flip] = points[flip,::-1,:]
        triangles = np.empty((len(components),3,3), dtype='<f4')
        triangles[:,:,axis] = level
        triangles[:,:,[u,v]] = points
        result.extend(triangles)
        accepted += 1
    if len(result)<len(original):
        np.asarray(result,dtype='<f4').tofile(destination / source.name)
    return source.stem, len(original), len(result), accepted


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("stats", type=Path)
    parser.add_argument("--workers", type=int, default=3)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    with ProcessPoolExecutor(args.workers) as pool:
        rows = list(pool.map(convert, ((p,args.output) for p in sorted(args.source.glob("*.bin"))), chunksize=2))
    stats={"scenes":len(rows),"original_triangles":sum(r[1] for r in rows),"optimized_triangles":sum(r[2] for r in rows),
           "changed_scenes":sum(r[1]!=r[2] for r in rows),"geometrically_equal_groups":sum(r[3] for r in rows)}
    args.stats.write_text(json.dumps(dict(stats,cells=rows),indent=1))
    print(stats,flush=True)


if __name__ == "__main__":
    main()
