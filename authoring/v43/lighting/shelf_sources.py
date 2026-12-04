"""Transform the LED line on each real upper display casing into building coordinates."""
import json
import math
from collections import defaultdict
from pathlib import Path
ROOT=Path(__file__).resolve().parents[3]
rows=json.loads((ROOT/'authoring/v42/retail/sites.json').read_text())
groups=defaultdict(list)
themes=[{'food','cafe','restaurant','leather','shoes'},{'electronics','sports','optical','arcade'},
        {'beauty','apparel','jewelry','salon'},{'home','furniture','book','stationery','garden'}]
for shop in rows:
    tone=next((i for i,group in enumerate(themes) if shop['category'] in group),4)
    for x,y,z,theta,width,depth in shop['wall_bays']:
        # showrooms.py wall(): LED at y=.661, z=.085; native rail depth is .44 m.
        x+=math.sin(theta)*.085*depth/.44;z+=math.cos(theta)*.085*depth/.44
        tile=f'{math.floor(x/16)},{math.floor(z/16)}'
        groups[tile].append([round(x,3),round(y+.657,3),round(z,3),round(theta,4),tone])
out=ROOT/'assets/v43/lighting/shelf-sources.json'
out.write_text(json.dumps(groups,separators=(',',':'))+'\n')
print(len(groups),'cells',sum(map(len,groups.values())),'working display LED bars')
