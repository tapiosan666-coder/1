"""Bring the editable Food Shop plan and its occupied polygons into the fitted window plan."""
import json
import math
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
source = ROOT / 'source/v32/sales-design.json'
plan = json.loads((Path(__file__).with_name('market-plan.json')).read_text())
design = json.loads(source.read_text())
store = next(store for store in design['stores'] if store['id'] == 'C1F-CSE-3')
handled = set()
for item in store['placements']:
    move = plan.get(item['id'])
    if not move:
        continue
    handled.add(item['id'])
    old_x, old_z = move['from']
    x, z = move['to']
    theta = math.radians(move['turn_deg'])
    if [item['p'][0], item['p'][2]] == [x, z]:
        assert math.isclose(item['yaw'], move['yaw_before'] + theta)
        continue
    assert math.dist([item['p'][0], item['p'][2]], [old_x, old_z]) < 0.001
    item['p'][0], item['p'][2] = x, z
    item['yaw'] += theta
    for ring in item['footprint']['coordinates']:
        for vertex in ring:
            dx, dz = vertex[0] - old_x, vertex[1] - old_z
            vertex[:] = [x + dx*math.cos(theta) + dz*math.sin(theta),
                         z - dx*math.sin(theta) + dz*math.cos(theta)]
assert handled == set(plan)
source.write_text(json.dumps(design, ensure_ascii=False, separators=(',', ':')))
