extends "res://sales_v34.gd"

## The live sales assemblies own fixture collision as well as their visuals.
## Install the player's room immediately; order the remaining storefronts by view
## and amortize installation as the player approaches or turns a corner.
var waiting_stores: Array[Dictionary] = []
var last_position := Vector3.INF
var last_facing := Vector3.ZERO
var start_phase := true

var fixture_bounds: Dictionary = {}

func near_sales(point: Vector3, store: Dictionary) -> float:
 # In large anchors the original sales floor can extend 120 m beyond this
 # storefront installation. Deep departments are already streamed by district.
 # Track the actual fitted polygon(s), so a customer at the far end cannot
 # repeatedly instantiate and retire the front-of-store fixtures.
 if not fixture_bounds.has(store.id):
  var bounds: Array[Rect2] = []
  var shape: Dictionary = store.scope
  var polygons: Array = shape.coordinates if shape.type == "MultiPolygon" else [shape.coordinates]
  for polygon: Array in polygons:
   if polygon.is_empty() or polygon[0].is_empty(): continue
   var ring: Array = polygon[0]
   var rect := Rect2(Vector2(ring[0][0], ring[0][1]), Vector2.ZERO)
   for vertex: Array in ring: rect = rect.expand(Vector2(vertex[0], vertex[1]))
   bounds.append(rect)
  fixture_bounds[store.id] = bounds
 var here := Vector2(point.x, point.z)
 var closest := INF
 for rect: Rect2 in fixture_bounds[store.id]:
  closest = minf(closest, here.distance_squared_to(here.clamp(rect.position, rect.end)))
 return closest

func arrival_store(point: Vector3, facing: Vector3, store: Dictionary) -> bool:
 var delta: Vector3 = game.v3(store.entry) - point
 return near_sales(point, store) < 14.*14. or (delta.dot(facing)>0. and delta.length_squared() < 54.*54.)

func prepare_arrival(point: Vector3, facing: Vector3, deadline_usec: int) -> bool:
 if point.y <= -1. or point.y >= 5.: return true
 for store: Dictionary in data.stores:
  if active.has(store.id) or not arrival_store(point,facing,store): continue
  if Time.get_ticks_usec() >= deadline_usec: return false
  install_store(store)
 return true

func update_near() -> void:
 var point: Vector3 = game.player.position
 var facing := -Vector3(game.player.global_transform.basis.z)
 var has_relocated := not last_position.is_finite() or last_position.distance_squared_to(point)>18.*18.
 last_position=point
 last_facing=facing
 waiting_stores.clear()
 for store: Dictionary in data.stores:
  var entrance: Vector3=game.v3(store.entry)
  if active.has(store.id):
   if beyond_resident_range(point,entrance): pending_retirements[store.id]=entrance
   continue
  if point.y<=-1. or point.y>=5. or (point.distance_squared_to(entrance)>=78.*78. and near_sales(point,store)>=12.*12.):
   continue
  if near_sales(point,store)<9.*9. or ((start_phase or has_relocated) and arrival_store(point,facing,store)):
   install_store(store)
  else:
   waiting_stores.append(store)
 waiting_stores.sort_custom(func(a:Dictionary,b:Dictionary)->bool:
  return near_sales(point,a)<near_sales(point,b))
 start_phase=false
 report.v34_pending_retirements_peak=maxi(int(report.get("v34_pending_retirements_peak",0)),pending_retirements.size())

func _process(delta:float)->void:
 # Preserve the parent's retirement bookkeeping; its refresh() is virtual.
 # Near stationary shoppers need no repeated all-store scans every 0.4 s.
 if not is_instance_valid(game) or not is_instance_valid(game.player): return
 var point:Vector3=game.player.position
 var facing:Vector3=-game.player.global_transform.basis.z
 if last_position.distance_squared_to(point)<1.0 and absf(point.y-last_position.y)<.30 and last_facing.dot(facing)>.93:
  elapsed=0.
 super._process(delta)
 if not waiting_stores.is_empty():
  var store:Dictionary=waiting_stores.pop_front()
  if not active.has(store.id) and point.y> -1. and point.y<5. and (point.distance_squared_to(game.v3(store.entry))<78.*78. or near_sales(point,store)<12.*12.):
   install_store(store)


func install_store(store: Dictionary) -> void:
 super.install_store(store)
 var runtime:Node=game.get_node("V30_Runtime")
 if runtime.sun_cover!=null and active.has(store.id):
  runtime.sun_cover.prepare(active[store.id])
