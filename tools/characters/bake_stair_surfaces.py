"""Identify the four authored floor levels of each public stair run in the support material."""
from collections import defaultdict
import json
from pathlib import Path

root = Path(__file__).resolve().parents[2]
routes = json.loads((root / "source/physical-routes-v11.json").read_text())
flights = defaultdict(list)
for route in routes:
    if route["kind"] != "two-flight physical stair support" or not route["id"].endswith("-UP"):
        continue
    if route["id"].split("-")[0] not in {"A", "B", "C"}:
        continue
    for i in (2, 5):
        a, b = route["points"][i:i+2]
        sp = tuple(round(k, 4) for k in [a[0], a[2], b[0], b[2]])
        flights[sp].append((a[1], b[1]))
def vec4(values):
    return "vec4(" + ",".join(f"{v:.5f}" for v in values) + ")"
def data(key, rows):
    return f"const vec4 {key}[] = {{\n" + ",\n".join("  "+vec4(row) for row in rows) + "\n};\n"
assert all(len(v) == 4 for v in flights.values())
src = "// Generated from source/physical-routes-v11.json with tools/characters/bake_stair_surfaces.py.\n"
src += data("flight_ends", flights.keys())
src += data("low_landings", ([p[0] for p in sorted(rows)] for rows in flights.values()))
src += data("high_landings", ([p[1] for p in sorted(rows)] for rows in flights.values()))
src += """
// Only the authored ends of the smooth walking plane are displaced. The treads,
// landings and collision mesh are separate resources.
float public_stair_soffit(vec3 p) {
    for (int i = 0; i < flight_ends.length(); i++) {
        vec2 start = flight_ends[i].xy;
        vec2 end = flight_ends[i].zw;
        if (any(greaterThan(abs(p.xz - (start + end) * .5), abs(end-start)*.5 + vec2(1.18)))) continue;
        vec2 direction = normalize(end-start);
        vec2 delta = p.xz - start;
        float along = dot(delta,direction);
        bool bottom = abs(along) < .025;
        bool top = abs(along-length(end-start)) < .025;
        if ((!bottom && !top) || abs(dot(delta,vec2(-direction.y,direction.x))) > 1.09) continue;
        vec4 dy = abs(vec4(p.y) - (bottom ? low_landings[i] : high_landings[i]));
        if (min(min(dy.x,dy.y),min(dy.z,dy.w)) < .024) return .245;
    }
    return 0.0;
}
"""
(root / "assets/characters/stair_surfaces.gdshaderinc").write_text(src)
