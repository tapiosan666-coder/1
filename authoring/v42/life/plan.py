"""Place people in relation to existing counters, displays, gathering points and seats.

Each proposal offers several short service/browsing routes. The Godot bake filters
these against the finished floors, full furniture collisions and other users.
Coordinates are metres in the real player world, not board-map coordinates.
"""
import hashlib
import json
import math
import random
import sys
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
FLOORS = {"B1": -5.35, "1F": 0., "2F": 5.525, "3F": 10.875, "RF": 16.4}
rows = []


def read(name):
    return json.loads((ROOT / name).read_bytes())


def seed(label):
    return int.from_bytes(hashlib.sha256(label.encode()).digest()[:4], "big")


def propose(id_, wing, floor, role, focus, nx, nz, distance, approach=1.7, fair=False, group="", seated=False, floor_y=None):
    # Front is the unit vector from the exhibit towards its standing bay.
    x, _, z = focus
    y = FLOORS[floor] if floor_y is None else floor_y
    n = math.hypot(nx, nz)
    if n < .001:
        return
    nx, nz = nx / n, nz / n
    rng = random.Random(seed(id_))
    alternatives = []
    for side, outset, a in [(0.,0.,approach),(.52,.08,approach),(-.52,.08,approach),
                             (-.2,.03,.85),(.21,.06,.8),(0.,.12,0.)]:
        if seated and alternatives:
            break
        px=x+nx*(distance+outset)+nz*side
        pz=z+nz*(distance+outset)-nx*side
        ax=px+nx*a*.55+nz*a*.84
        az=pz+nz*a*.55-nx*a*.84
        alternatives.append([[round(ax,3),y,round(az,3)],[round(px,3),y,round(pz,3)]])
        if a and not seated:
            alternatives.append([[round(px+nx*a*.55-nz*a*.84,3),y,round(pz+nz*a*.55+nx*a*.84,3)],
                                 [round(px,3),y,round(pz,3)]])
    rows.append(dict(id=id_,wing=wing,floor=floor,role=role,yaw=round(math.atan2(nx,nz),5),
                     focus=[round(x,3),y,round(z,3)],options=alternatives,group=group,
                     fair=fair,seat=seated,seed=rng.randrange(2147483647)))


def main(out):
    # New courtyard seat roots sit on a graded terrace above the 1F datum.
    for r in read('assets/v42/gardens/visitor-seats.json'):
        nx,nz=r['facing'];p=r['p']
        propose(r['id'],'C','1F','rest',p,-nx,-nz,0.,0.,seated=True,floor_y=p[1])
    if len(sys.argv)>2:
        for r in json.loads(Path(sys.argv[2]).read_bytes()):
            nx,nz=r['facing'];p=r['p'];sitting=r['role']=='sit'
            activity=('eat' if r['program'] in ('food','tea','terrace','market') else 'rest') if sitting else r['role']
            propose(r['id'],r['wing'],r['floor'],activity,p,-nx,-nz,0.,0. if sitting else 1.6,seated=sitting,floor_y=p[1])
    stations=read("source/v39retail/stations.json")
    sites=defaultdict(list)
    for s in stations:
        sites[s["id"]].append(s)
    for store,ss in sorted(sites.items()):
        # Select different work stations in larger tenants. A cashier stands on
        # the employee side, leaving the authored customer stop on the other side.
        checkouts=[s for s in ss if s["kind"]=="checkout"]
        displays=[s for s in ss if s["kind"]=="floor"]
        rng=random.Random(seed(store))
        if checkouts:
            s=checkouts[0]
            nx,nz=math.sin(s["yaw"]),math.cos(s["yaw"])
            propose(store+"/counter",s["wing"],s["floor"],"serve",s["p"],-nx,-nz,1.03,1.35)
        if displays and (not checkouts or rng.random()<.75):
            s=rng.choice(displays)
            role=("stock" if s["category"] in ("food","pharmacy","home","apparel","book") and rng.random()<.52
                  else "order" if s["category"] in ("restaurant","cafe") else "browse")
            px,_,pz=s["p"];sx,_,sz=s["stand"]
            propose(store+"/display",s["wing"],s["floor"],role,s["p"],sx-px,sz-pz,math.hypot(sx-px,sz-pz)+.20,rng.uniform(1.7,3.3))
        if len(displays)>2:
            s=displays[-1]
            propose(store+"/stock",s["wing"],s["floor"],"stock",s["p"],math.sin(s['yaw']),math.cos(s['yaw']),s['depth']*.5+.65,1.1)
    # Existing fair and outdoor facilities have actual front vectors and footprint.
    for s in read("source/v16/commons.json")["instances"]:
        model=s["model"];p=s["p"];nx,nz=s["n"];floor=list(FLOORS)[s['level']+1]
        kind={'fair_food_booth':'order','fair_craft_booth':'browse','melon_food_truck':'order',
              'produce_market_bay':'stock','deli_refrigerated_showcase':'browse','cinema_ticket_kiosk':'order',
              'information_counter':'serve','repair_pickup_counter':'serve','digital_info_pylon':'guide',
              'kids_play_tower':'watch','dog_service_station':'watch','capsule_toy_machine':'browse'}.get(model)
        if kind:
            verts=s["footprint"]["coordinates"][0]
            front=max((v[0]-p[0])*nx+(v[1]-p[2])*nz for v in verts)
            if kind=='serve':
                nx,nz=-nx,-nz
            propose(s['id']+"/activity",s['wing'],floor,kind,p,nx,nz,front+.85,2.0,s.get('activation')=='aichi_fair')
        if model=="outdoor_bench":
            # Seat roots face away from their backrests. The seated bake
            # validates the top of the real bench under the pelvis.
            propose(s["id"]+"/rest",s['wing'],floor,"rest",p,-nx,-nz,0.,0.,seated=True)
    for row in read('authoring/v40/density/galleries/sites.json'):
        w,host,x,y,z,yaw,width,depth=row[:8]
        if depth>4:continue
        floor=min(FLOORS,key=lambda k:abs(FLOORS[k]-y))
        propose(host+'/view',w,floor,'browse',[x,y,z],math.sin(yaw),math.cos(yaw),depth/2+.98,2.3)
    for i,p in enumerate(read('source/v39field/dispatch.json')):
        x,_,z=p['pos'];stand=p['stand']
        propose('info-'+str(i),p['wing'],p['floor'],'guide',p['pos'],stand[0]-x,stand[2]-z,1.19,1.8)
    for r in read("source/v36/dining-programs.json")['rooms']:
        for i,s in enumerate(r['placements']):
            if s['program'] not in ('family_booth','family_table','host_station'):continue
            p=s['p'];nx,nz=math.sin(s['yaw']),math.cos(s['yaw'])
            if s['program']=='host_station':
                propose(r['id']+'/host-'+str(i),r['wing'],r['floor'],'serve',p,-nx,-nz,1.03,1.2)
            elif s['program']=='family_booth':
                for sign in [-1,1]:
                    propose(r['id']+f'/dining-{i}-{sign}',r['wing'],r['floor'],'eat',p,sign*nx,sign*nz,.82,0.,seated=True)
    # Terrace, bench and market social bays. A pair waits near a real job or
    # landmark, with head and shoulders oriented to the other speaker.
    anchors=[
      ('A','2F','west-glass',351.1,-13.1),('A','2F','west-library',360.9,-36.3),
      ('B','3F','clock-east',20.2,10.2),('B','3F','clock-north',7.3,-4.8),
      ('B','B1','market-west',-149.,-7.),('B','B1','market-east',108.,-12.),
      ('C','1F','rain-garden',43.,-334.),('C','1F','rain-rim',37.,-327.),
      ('A','1F','west-mobile',352.2,-28.4),('B','1F','time',17.7,13.),
      ('C','1F','food-truck',-83.1,-313.2)
    ]
    for bench_index,r in enumerate(read('source/v13/amenities-public.json')['instances']):
        if not r['asset'].endswith('public_bench'):continue
        group=r['group']
        if '-C-RF-' in group:continue # v41 superseded these old positions.
        w='B' if group.startswith('V13-BRF') else group.split('-')[2];floor='RF';p=r['p'];nx,nz=r['front']
        propose(group+'/seat-'+str(bench_index),w,floor,'rest',p,-nx,-nz,0.,0.,seated=True)
    for a in read('assets/v41/roof-rest/mounts.json'):
        x,_,z=a['position'];nx,nz=a['normal']
        anchors.append(('C','RF',a['id'],x+nx*3.1,z+nz*3.1))
    for i,(w,floor,tag,x,z) in enumerate(anchors):
        rng=random.Random(seed(tag))
        for attempt in range(14):
            theta=rng.uniform(0,2*math.pi);radius=rng.uniform(.5,6.5)
            gx=x+math.sin(theta)*radius;gz=z+math.cos(theta)*radius
            facing=rng.uniform(0.,2.*math.pi)
            nx,nz=math.sin(facing),math.cos(facing)
            group=f"{tag}:{attempt}"
            for side in [-1,1]:
                propose(f"social-{tag}-{side}",w,floor,"talk",[gx,0,gz],side*nx,side*nz,.81,0.,group=group)
    Path(out).write_text(json.dumps(rows,ensure_ascii=False,separators=(',',':')))
    print(len(rows),'candidates')
if __name__=='__main__':main(sys.argv[1])
