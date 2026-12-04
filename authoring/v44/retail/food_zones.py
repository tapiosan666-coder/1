"""Index only the fitted food departments in the original authored inventory."""
import json,sys
from pathlib import Path
from collections import defaultdict
from interiors import ROOT
r=lambda path:json.loads(path.read_text())
def zones():
    sites=r(ROOT/'authoring/v42/retail/sites.json')
    chilled=r(ROOT/'authoring/v42/retail/chilled.json')
    layouts=r(ROOT/'authoring/v43/retail/cold-layouts.json')
    floors=r(ROOT/'source/v37/departments.json')
    specs={x['id']:x for x in floors}
    result=defaultdict(list)
    for site in sites:
        if site['category']!='food':continue
        id=site['id']
        for i,(x,y,z,*rest) in enumerate(site['islands']):
            ed=i%3 if id in ('AB1-001','B1-AE1','B1-AW1') else (specs[id]['seed']+i)%3
            result[id].append([x,z,ed])
    for item in chilled:
        p=item['p'];skus={x[0] for x in layouts[item['model']]}
        department=1 if 'salmon' in skus else 6 if 'milk' in skus else 3
        result[item['store']].append([p[0],p[2],department])
    return result
if __name__=='__main__':
    Path(__file__).with_name('food-zones.json').write_text(json.dumps(zones(),separators=(',',':')))
