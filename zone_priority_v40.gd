extends RefCounted

## Immutable spatial index and transfer endpoints are shared read-only. This job
## scores candidate cells on the worker pool without touching the scene tree.
var index: Dictionary
var transfers: Dictionary
var point: Vector3
var predicted: Vector3
var facing: Vector3
var fair: bool
var result: Array = []

const TILE := 48.0

static func distance2(d: Dictionary, at: Vector3) -> float:
 var dx := maxf(0., absf(at.x - (float(d.x)+.5)*TILE) - TILE*.5)
 var dz := maxf(0., absf(at.z - (float(d.z)+.5)*TILE) - TILE*.5)
 return dx*dx + dz*dz

static func floor_for(y: float) -> int:
 if y < -1.: return -1
 if y > 15.4: return 3
 if y > 9.8: return 2
 if y > 4.5: return 1
 return 0

func gather(at: Vector3, radius: float, offset: float, found: Dictionary) -> void:
 var level := floor_for(at.y)
 for x in range(floori((at.x-radius)/TILE), floori((at.x+radius)/TILE)+1):
  for z in range(floori((at.z-radius)/TILE), floori((at.z+radius)/TILE)+1):
   for d: Dictionary in index.get(Vector2i(x,z), []):
    var reach: float
    var bias: float
    var dl := absi(level-int(d.level))
    match str(d.tier):
     "physics": reach=80.; bias=-22.
     "shell": reach=185.; bias=-12.
     "event":
      if not fair or at.y<=-1. or at.y>=13.:continue
      reach=135.; bias=-3.
     _:
      if (at.y< -1. and int(d.level) not in [-1,0]) or (at.y>15.4 and int(d.level) not in [2,3]):continue
      if at.y>=-1. and at.y<=15.4 and (int(d.level)<0 or (int(d.level)>2 and at.y<=9.8)):continue
      reach=92. if d.tier=="interior" else 75.
      bias=3.+dl*8.
    var dist:=sqrt(distance2(d,at))
    if dist > minf(radius,reach):continue
    var align:=Vector3((float(d.x)+.5)*TILE-at.x,0,(float(d.z)+.5)*TILE-at.z).normalized().dot(facing)
    var priority:=dist+bias+offset-clampf(align,0.,1.)*8.
    var id:String=d.id
    if not found.has(id) or found[id][0]>priority:found[id]=[priority,d]

func run() -> void:
 var found: Dictionary={}
 gather(point,185.,0.,found)
 if predicted.distance_squared_to(point)>1.:gather(predicted,78.,19.,found)
 var cell:=Vector2i(floori(point.x/TILE),floori(point.z/TILE))
 for x in range(cell.x-1,cell.x+2):
  for z in range(cell.y-1,cell.y+2):
   for route:Array in transfers.get(Vector2i(x,z),[]):
    if point.distance_squared_to(route[0])<15.*15.:
     gather(route[1],27.,18.,found)
 var ranked:=found.values()
 ranked.sort_custom(func(a:Array,b:Array)->bool:return a[0]<b[0])
 for entry:Array in ranked:result.append(entry[1])
