extends SceneTree
## Checks destination pins against the physical outer comb, including which end
## boards for a given direction. Run with --script in the Godot project.
const MallMap = preload("res://map_v7.gd")
const Machine = preload("res://es_mechanical_mesh_v34.gd")
const Atlas = preload("res://atlas_cache_v40.gd")
func _initialize() -> void:
 var flight_list: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/v30/world/context.json")).manifest.escalators
 var original: Array = JSON.parse_string(FileAccess.get_file_as_string("res://source/v32/map-data.json"))
 var floors := MallMap.with_escalator_landings(original, flight_list)
 var available := {}
 var errors: Array = []
 var unavailable := 0
 for floor_data: Dictionary in floors:
  var cached := Atlas.read(floor_data.wing + "-" + floor_data.label)
  if cached.get("es_layout", []) != floor_data.get("es_layout", []):
   errors.append("Atlas: %s/%s" % [floor_data.wing,floor_data.label])
  for item: Dictionary in floor_data.items:
   if item.kind != "エスカレーター":continue
   if not item.implemented:
    unavailable += 1
    if item.has("boarding"): errors.append("Unavailable listed as a landing: " + str(item.id))
    continue
   var key := "%s/%s" % [item.id,int(floor_data.level)]
   if available.has(key): errors.append("Duplicate: " + key)
   available[key] = item
 for e: Dictionary in flight_list:
  for upper: bool in [false,true]:
   var key := "%s/%s" % [e.id,int(e.levels[1 if upper else 0])]
   if not available.has(key):
    errors.append("Missing: " + key)
    continue
   var item: Dictionary = available[key]
   var expected_boarding: bool = (e.direction == "DOWN") if upper else (e.direction == "UP")
   var pos := Vector2(item.point[0]+429.,item.point[1]-46.)
   var d := pos - Vector2(e.c[0],e.c[2])
   var axis := Vector2(e.u[0],e.u[1]).normalized()
   var comb_s := float(e.run_m)*.5 + Machine.PLATE_END
   var heading := 1.0 if e.direction=="UP" else -1.0
   if item.boarding != expected_boarding or absf(d.cross(axis))>.005 or absf(d.dot(axis)-(comb_s if upper else -comb_s))>.005 or item.travel_vector.dot(axis)*heading<.999:
    errors.append("Position or direction: " + key)
 if flight_list.size()!=42 or available.size()!=84:errors.append("Flight inventory")
 if unavailable!=0:errors.append("Retired shaft shown on the public guide")
 print(JSON.stringify({"flight_count":flight_list.size(),"physical_ends":available.size(),"unavailable_mentions":unavailable,"errors":errors}))
 quit(0 if errors.is_empty() else 1)
