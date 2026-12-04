"""Give named visitors multi-stop itineraries across distinct checked locations."""
import collections,hashlib,json,math,re,sys
from pathlib import Path
root=Path(__file__).resolve().parents[3]
source=json.loads(Path(sys.argv[1]).read_text())
stable=lambda s:int.from_bytes(hashlib.sha256(s.encode()).digest()[:4],"little")&0x7fffffff
wardrobes="visitor courier field raincoat harbor ceramist linen atelier jacket curator weekender reader".split()
residents=[];floor_counts=collections.Counter();sectors=collections.defaultdict(set)
def venue(site):
    return re.sub(r"-(?:serve|stock|order|browse|sit)-\d+$","",site.split("/")[0])
for floor in source["floor_counts"]:
    trips=[r for r in source["routes"] if r["wing_floor"]==floor and len({venue(s) for s in r["stops"]})==2]
    adjacency=collections.defaultdict(list)
    for i,r in enumerate(trips):
        for end in r["stops"]:adjacency[end].append(i)
    available=set(range(len(trips)))
    # Leave room for the original browsing/queue and worker populations.
    # One base walk for each two destinations is already a busy upper floor.
    goal=max(3,int(len(adjacency)*.56))
    use=collections.Counter()
    for first in sorted(range(len(trips)),key=lambda i:(trips[i]["kinds"].count("commons")*-1,stable(str(trips[i]["stops"])))):
        if first not in available or floor_counts[floor]>=goal:continue
        r=trips[first];a,b=r["stops"]
        if use[a]>=3 or use[b]>=3:continue
        seed=stable(floor+a+"-"+b)
        points=list(r["points"]);stops=[a,b];look=list(r["look"]);stop_nodes=[0,len(points)-1]
        choices=[i for i in adjacency[b] if i!=first and i in available and venue(a) not in {venue(s) for s in trips[i]["stops"]} and use[next(s for s in trips[i]["stops"] if s!=b)]<3]
        if choices:
            follow=min(choices,key=lambda i:(use[next(s for s in trips[i]["stops"] if s!=b)],stable(str(seed)+str(i))))
            extra=trips[follow];rev=extra["stops"][1]==b
            branch=extra["points"][::-1] if rev else extra["points"]
            assert math.dist(points[-1],branch[0])<.015
            points.extend(branch[1:]); stop_nodes.append(len(points)-1)
            stops.append(extra["stops"][0 if rev else 1]);look.append(extra["look"][0 if rev else 1])
            available.remove(follow)
        available.remove(first)
        for s in stops:use[s]+=1
        identity=f"trip/{floor}/{a}_to_{stops[-1]}"
        if any(x['id']==identity for x in residents):identity+=f"_{seed}"
        idx=len(residents)
        route={"id":identity,"wardrobe":wardrobes[seed%len(wardrobes)],"floor":floor,"seed":seed,"points":points,"stops":stops,"stop_nodes":stop_nodes,"look":[round(n,5) for n in look]}
        # A second distinct destination allows an individual to choose at its
        # home window. No route ever switches halfway along a corridor.
        alternatives=[i for i in adjacency[a] if trips[i]["stops"]!=r["stops"] and
                      venue(b) not in {venue(s) for s in trips[i]["stops"]} and venue(stops[-1]) not in {venue(s) for s in trips[i]["stops"] if s!=a}]
        branches=[points]
        if alternatives:
            other=trips[min(alternatives,key=lambda i:stable(identity+str(i)))]
            rev=other["stops"][0]!=a
            points2=other["points"][::-1] if rev else other["points"]
            route["alternative"]={"points":points2,"stops":other["stops"][::-1] if rev else other["stops"],
                                "stop_nodes":[0,len(points2)-1],"look":[round(n,5)for n in (other["look"][::-1] if rev else other["look"])]}
            assert math.dist(points[0],points2[0])<.015
            branches.append(points2)
        residents.append(route);floor_counts[floor]+=1
        for branch in branches:
          for p,q in zip(branch,branch[1:]):
            n=math.ceil(math.dist(p,q)/8)
            for j in range(n+1):
                f=j/max(1,n)
                x=math.floor((p[0]+(q[0]-p[0])*f)/32);z=math.floor((p[2]+(q[2]-p[2])*f)/32)
                sectors[f"{x},{z}"].add(idx)
out={"routes":residents,"sectors":{k:sorted(v) for k,v in sectors.items()},"floors":dict(floor_counts)}
(root/"assets/v43/life/tours.json").write_text(json.dumps(out,separators=(",",":")))
print(len(residents),dict(floor_counts))
