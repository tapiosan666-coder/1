"""Intersect actual shipping display references, service positions and the roastery refit with all tenant IDs."""
import json,sys,collections,hashlib
from pathlib import Path
root=Path(__file__).resolve().parents[2]
def read(p):return json.loads((root/p).read_text())
boxes=read('source/v39retail/display-programs.json');services=read('source/v39retail/stations.json');prior=read('source/v38/production.json');stores=read('source/v36/store-studios.json')
facets=collections.defaultdict(list)
for site in services:facets[site['id']].append(site)
out={}
for s in stores:
 key=s['id'];old=prior[key];models=[]
 for p in s['placements']:
  asset=p.get('mesh',f"{s['category']}-{p['role']}-{s['variant']}")
  if asset in boxes:models.append({'role':p['role'],'model':asset,'p':p['p'],'in_existing_assembly':'refit' in p})
 spaces=facets[key]
 out[key]={'wing':s['wing'],'floor':s['floor'],'category':s['category'],'brand':s['brand'],'v38_retained_fittings':not any(old[k] for k in ['existing_bays','wall_collections','room_sets']),'rebuilt_displays':models,'services':[a['index'] for a in spaces],'roastery_wall':key=='B1-010'}
stats={
 'tenant_ids':len(out),'floors':len({(s['wing'],s['floor'])for s in stores}),
 'rebuilt_host_meshes':len(boxes),'display_placements':sum(len(s['rebuilt_displays'])for s in out.values()),
 'display_stores':sum(bool(s['rebuilt_displays'])for s in out.values()),
 'service_stores':len({s['id']for s in services}),'service_placements':len(services),
 'service_support':dict(collections.Counter(s['kind'] for s in services)),'service_program_meshes':len({s['program']for s in services}),
 'preserved_specialty_hosts':sum(len(r['placements'])for r in stores)-sum(len(s['rebuilt_displays'])for s in out.values()),
 'changed_stores':sum(bool(s['rebuilt_displays'] or s['services'] or s['roastery_wall'])for s in out.values()),
 'distinct_stock_designs':len({w for s in boxes.values()for w in s['merchandise']}),
 'v38_retained_stores_now_served':sum(s['v38_retained_fittings'] and bool(s['rebuilt_displays']or s['services']or s['roastery_wall'])for s in out.values()),
 'roastery_wall_replacements':1,'brand_mastheads':len(read('source/v39retail/brand-index.json')),'individually_art_approved':False}
(root/'source/v39retail/construction.json').write_text(json.dumps(out,ensure_ascii=False,separators=(',',':')))
(root/'source/v39retail/coverage.json').write_text(json.dumps(stats,ensure_ascii=False,indent=2));print(json.dumps(stats))
