"""Output the normal wing shells selected by the approved v33/v32/v31 precedence."""
import json
from pathlib import Path
import sys
project=Path(__file__).resolve().parents[2]
def read(name):
 return json.loads((project/name).read_text(encoding='utf-8'))
prepared={r['id']:r['path'] for r in read('source/v33/prepared-world.json')['rows']}
invalid=set(read('source/v32/cache-policy.json')['invalid_v31_scene_ids'])
namespace=read('source/v31/cache-profile.json')['namespace']
result=[]
for d in read('assets/v30/world/index.json')['zones']:
 if d['tier']!='shell':continue
 key=d['id']
 local=(f'res://assets/v32/world/{key}.scn' if key in invalid else f'res://assets/v31/world/{namespace}/{key}.scn')
 result.append(next(path for path in (prepared.get(key),local,d['path']) if path and (project/path[6:]).is_file()))
Path(sys.argv[1]).write_text(json.dumps(result),encoding='utf-8')
