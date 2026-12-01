"""Choose connected, capsule-checked locations and short browsing/walking tracks for persistent identities."""
from collections import defaultdict,deque
from pathlib import Path
from check_service_clearance import hazards, blocked
import json,math,random,sys
root=Path(__file__).resolve().parents[2]; raw=json.loads(Path(sys.argv[1]).read_text())
rs=Path(sys.argv[2]);arr=defaultdict(dict);params={}; targets={'A':[180,420,420,350,130],'B':[320,650,600,580,150],'C':[100,370,330,300,100]};levels=['B1','1F','2F','3F','RF']
floors=json.loads((root/'source/v30/map-data.json').read_text());wing_spawn={(f['wing'],f['label']):f['spawn'] for f in floors[:15]}
for i,t in enumerate(raw['tiles']):
 key=t['level'];params[key]=(t['base'],t['grid']);vals=json.loads((rs/(str(i)+'.json')).read_text())
 arr[key].update({(a,b):(h,bits) for a,b,h,bits in vals})
def neighbors(pos,g):
 i,j=pos;edges=g[pos][1]
 for target,edge in [((i+1,j),edges&1),((i-1,j),g.get((i-1,j),(0,0))[1]&1),((i,j+1),edges&2),((i,j-1),g.get((i,j-1),(0,0))[1]&2)]:
  if target in g and edge and abs(g[target][0]-g[pos][0])<=.22:yield target
r=random.Random(122734);records=[];report={};caches=[];destinations=[];index=json.loads((root/'assets/v30/world/context.json').read_text());es=index['manifest']['escalators']
service_trees=hazards()
shoppers=json.loads((root/'source/v19/shoppers.json').read_text())['people']
for wing in 'ABC':
 for floor,n in zip(levels,targets[wing]):
  key=wing+'-'+floor;g=arr[key];(ox,base,oz),step=params[key]
  physical=lambda a:(ox+a[0]*step,g[a][0],oz+a[1]*step)
  anchors=[tuple(v) for v in raw['anchors'][key]]
  # Include independently verified ES landings: the roof cafe and separate public
  # gardens do not all share a grid component, though the lifts and flights reach them.
  for machine in es:
   for endpoint in ('test_start','test_end'):
    x,y,z=machine[endpoint]
    if abs(y-base)<.25:anchors.append((x,z))
  for court in json.loads((root/'source/v36/public-courts.json').read_text()):
   if court['wing']==wing and court['floor']==floor:
    anchors.append((court['p'][0],court['p'][2]))
  roots=set()
  for x,z in anchors:
   i,j=round((x-ox)/step),round((z-oz)/step)
   options=[(a,b) for a in range(i-2,i+3) for b in range(j-2,j+3) if (a,b) in g]
   if options:
    best=min(options,key=lambda c:(ox+c[0]*step-x)**2+(oz+c[1]*step-z)**2)
    if (ox+best[0]*step-x)**2+(oz+best[1]*step-z)**2<3.24:roots.add(best)
  seen=set(roots);q=deque(seen)
  while q:
   p=q.popleft()
   for k in neighbors(p,g):
    if k not in seen:seen.add(k);q.append(k)
  if not seen:raise RuntimeError('No known shop connection '+key)
  stores=[s for s in json.loads((root/'source/v37/departments.json').read_text()) if s['wing']==wing and s['floor']==floor]
  others=[s['p'] for s in shoppers if s['wing']==wing and s['floor']==floor]
  def good(p):
   x,y,z=physical(p)
   if any((x-s['entry'][0])**2+(z-s['entry'][1])**2<2.1**2 for s in stores):return False
   if any((x-a[0])**2+(z-a[2])**2<2.35**2 for a in others):return False
   for e in es:
    if e['low_y']-.26<=y<=e['high_y']+.26:
     dx,dz=x-e['c'][0],z-e['c'][2];ux,uz=e['u']
     if abs(dx*ux+dz*uz)<e['run_m']/2+3. and abs(dz*ux-dx*uz)<2.5:return False
   return True
  eligible={p for p in seen if good(p)}
  # Reserve a reachable mutual-meeting position by a visited shop per level.
  waystore=sorted(stores,key=lambda s:-s['area'])[0]
  def dist_to_way(p):
   x,_,z=physical(p);return(x-waystore['entry'][0])**2+(z-waystore['entry'][1])**2
  wp=min(eligible,key=dist_to_way);destinations.append({'wing':wing,'floor':floor,'store':waystore['id'],'p':physical(wp)})
  available=list(sorted(eligible));r.shuffle(available);selected=set();paths=set();accepted=[]
  def make(p,spacing,force_static):
   if p in paths:return False
   rad=math.ceil(spacing/step)
   if any((p[0]+di,p[1]+dj) in paths for di in range(-rad,rad+1) for dj in range(-rad,rad+1) if (di*di+dj*dj)*step*step<spacing*spacing):return False
   x,y,z=physical(p);bundle=[p];role=r.choices([0,2,3],[39,44,17])[0];yaw=r.uniform(-math.pi,math.pi)
   if not force_static and r.random()<.23:
    dirs=[(1,0),(0,1),(-1,0),(0,-1)];r.shuffle(dirs)
    for di,dj in dirs:
     track=[p];last=p
     for kk in range(r.randint(2,5)):
      t=(last[0]+di,last[1]+dj)
      if t not in eligible or t in paths or t not in set(neighbors(last,g)) or abs(g[t][0]-y)>.035:break
      track.append(t);last=t
     if len(track)>=3:bundle=track;role=1;break
   if role==2:
    nearest=min(stores,key=lambda s:(s['entry'][0]-x)**2+(s['entry'][1]-z)**2)
    yaw=math.atan2(x-nearest['entry'][0],z-nearest['entry'][1])+r.uniform(-.34,.34)
   end=physical(bundle[-1]);dx,dz=end[0]-x,end[2]-z
   accepted.append([round(x,3),round(y,3),round(z,3),round(dx,3),round(dz,3),round(yaw,3),role]);paths.update(bundle);selected.add(p);return True
  for sep in (3.5,2.65,2.0,1.46):
   for p in available:
    if len(accepted)==n:break
    make(p,sep,sep<2)
   if len(accepted)==n:break
  if len(accepted)<n:raise RuntimeError((key,len(seen),len(eligible),len(accepted),n))
  # Keep fixed identity IDs and original v38 sites except where new v39 physical services intersect.
  baseline_paths=paths.copy()
  if key in service_trees:
   tree=service_trees[key]
   def cell_chain(row):
    x,y,z,dx,dz,*_=row;i,j=round((x-ox)/step),round((z-oz)/step)
    di,dj=round(dx/step),round(dz/step);length=max(abs(di),abs(dj))
    return [(i+(k*di//length if length else 0),j+(k*dj//length if length else 0)) for k in range(length+1)]
   for row in accepted:
    if not blocked(row,tree):continue
    old_chain=cell_chain(row);start=old_chain[0];paths.difference_update(old_chain)
    pending=deque([start]);visited={start};moved=False
    while pending:
     candidate=pending.popleft()
     di,dj=candidate[0]-start[0],candidate[1]-start[1]
     for adjacent in neighbors(candidate,g):
      if adjacent not in visited and adjacent in seen:
       visited.add(adjacent);pending.append(adjacent)
     new_chain=[(i+di,j+dj) for i,j in old_chain]
     if not all(point in eligible and point not in paths for point in new_chain):continue
     if any(b not in neighbors(a,g) for a,b in zip(new_chain,new_chain[1:])):continue
     if any(abs(g[c][0]-g[candidate][0])>.035 for c in new_chain):continue
     xnew,ynew,znew=physical(candidate);translated=[round(xnew,3),round(ynew,3),round(znew,3),*row[3:]]
     if blocked(translated,tree):continue
     row[:]=translated;paths.update(new_chain);moved=True;break
    if not moved:raise RuntimeError(('No clear alternative near new retail service',key,start))
  # A conversation needs two people facing each other, with a walkable sightline.
  stationary={(round((row[0]-ox)/step),round((row[2]-oz)/step)):idx for idx,row in enumerate(accepted) if row[-1]!=1}
  paired=set()
  for cell,idx in stationary.items():
   if idx in paired or accepted[idx][-1]!=3:continue
   partners=[]
   for di,dj in ((1,0),(-1,0),(0,1),(0,-1)):
    previous=cell
    for nstep in range(1,4):
     candidate=(previous[0]+di,previous[1]+dj)
     if candidate not in neighbors(previous,g):break
     previous=candidate
     other=stationary.get(candidate)
     if other is not None and other not in paired:
      partners.append((nstep,other));break
   if not partners:accepted[idx][-1]=0;continue
   _,other=min(partners)
   a,b=accepted[idx],accepted[other];a[-1]=b[-1]=3
   a[5]=round(math.atan2(a[0]-b[0],a[2]-b[2]),3)
   b[5]=round(math.atan2(b[0]-a[0],b[2]-a[2]),3)
   paired.update((idx,other))
  for p in sorted(roots):
   if p in eligible and p not in baseline_paths and r.random()<.18 and p not in paths:caches.append(list(physical(p)))
  start=len(records);records.extend(accepted);report[key]={'start':start,'count':n,'verified_cells':len(g),'connected_cells':len(seen),'eligible_sites':len(eligible),'walking':sum(s[-1]==1 for s in accepted)}
  print(key,n,len(seen),len(eligible),len(caches),flush=True)
out={'schema':1,'records':records,'areas':report,'destinations':destinations,'cache_points':caches}
(root/'source/gameplay/identity-sites.json').write_text(json.dumps(out,separators=(',',':'),ensure_ascii=False))
