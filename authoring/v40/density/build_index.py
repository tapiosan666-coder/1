"""Compile the public spaces and shop displays into the district stream's spatial index."""
from pathlib import Path
import argparse
import json
import math
import re

PROJECT = Path(__file__).resolve().parents[3]
ASSETS = PROJECT / 'assets' / 'v40' / 'density'
PACKAGES = ('basement', 'galleries', 'commons', 'retail')


def build(packages):
    old_centres = json.loads((PROJECT / 'source/v38/cells.json').read_text())
    elevations = {key.split('_')[0]: coords[1] for key, coords in old_centres.items()}
    rows = []
    paths = set()
    for name in packages:
        for entry in json.loads((ASSETS / name / 'index.json').read_text()):
            path = entry['path']
            if not path.startswith(f'res://assets/v40/density/{name}/') or path in paths:
                raise ValueError(f'Unexpected or duplicate scene: {path}')
            if not (PROJECT / path.removeprefix('res://')).is_file():
                raise FileNotFoundError(path)
            x, z = map(float, entry['center'])
            radius = float(entry['radius'])
            if not (all(map(math.isfinite, (x, z, radius))) and radius > 0):
                raise ValueError(f'Invalid footprint: {entry}')
            y = elevations[entry['floor']]
            row = [path, x, y, z, radius]
            lights = []
            for fixture in entry.get('lights', []):
                position, target, color = fixture['p'], fixture['target'], fixture['color']
                if len(position) != 3 or len(target) != 3 or not all(map(math.isfinite, position + target)):
                    raise ValueError(f'Invalid light position or aim: {fixture}')
                if math.dist(position, target) < .01 or not re.fullmatch(r'#[0-9a-fA-F]{6}', color):
                    raise ValueError(f'Invalid light direction or colour: {fixture}')
                lights.append([position, target, color])
            if lights:
                row.append(lights)
            rows.append(row)
            paths.add(path)
    (ASSETS / 'cells.json').write_text(json.dumps(sorted(rows), separators=(',', ':')) + '\n')
    return len(rows)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('packages', nargs='*', help='Build a subset during authoring. Defaults to all four.')
    args = parser.parse_args()
    print(f'{build(args.packages or PACKAGES)} streamed scenes')
