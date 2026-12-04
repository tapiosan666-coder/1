extends SceneTree
var failed:Array[String]=[]
func _initialize()->void:call_deferred("run")
func record(ok:bool,message:String)->void:
 if not ok and failed.size()<30:failed.append(message)
func local_error(a:Transform3D,b:Transform3D)->float:
 return maxf(a.origin.distance_to(b.origin),maxf(a.basis.x.distance_to(b.basis.x),maxf(a.basis.y.distance_to(b.basis.y),a.basis.z.distance_to(b.basis.z))))
func run()->void:
 if RenderingServer.get_video_adapter_name().is_empty():
  push_error("This check reads native MultiMesh buffer transforms and requires a rendering device");quit(2);return
 RenderingServer.set_render_loop_enabled(false)
 var game=load("res://main.tscn").instantiate()
 game.runtime_catalogs_v36=game.read_json("res://assets/v36/catalog-index.json")
 var palette:Dictionary=load("res://assets/v36/runtime-palette.tres").get_meta("materials")
 var observer:=CharacterBody3D.new()
 root.add_child(observer)
 var staff=load("res://staff_doors.gd").new()
 root.add_child(staff)
 staff.setup(game.read_json("res://assets/v30/world/context.json").manifest.staff_doors,palette,observer)
 var lifts=load("res://elevators_v11.gd").new()
 root.add_child(lifts)
 lifts.setup(game.read_json("res://source/elevators-v7.json"),observer,palette,load("res://assets/NotoSansCJKjp-Regular.otf"))
 var door_count:int=staff.doors.size()
 var maximum:=0.
 var render_transforms:=0
 for i in door_count:
  var row:Dictionary=staff.doors[i]
  for opened in [true,false]:
   staff.set_open(i,opened)
   var local_pivot:Transform3D=row.pivot.transform
   for binding:Array in staff.batches.slots[i].values():
    var actual:Transform3D=binding[0].get_instance_transform(binding[1])
    actual.origin+=binding[2]
    var error:=local_error(actual,local_pivot*binding[3])
    maximum=maxf(maximum,error)
    record(error<.0001,str(row.data.id)+" visual out of alignment")
    render_transforms+=1
   var collider:=row.pivot.get_child(0) as CollisionShape3D
   record(collider!=null and not collider.disabled,str(row.data.id)+" missing collision")
   record(collider.shape.size.is_equal_approx(Vector3(row.data.leaf_width_m,row.data.height_m,.042)),str(row.data.id)+" collision extent")
 var shafts:=0
 var landings:=0
 for lift:Dictionary in lifts.records:
  var shaft=lifts.get_node("EnclosedShaft_"+str(lift.data.id))
  var visual=shaft.get_node_or_null("ShaftAndLandingFinishes")
  record(visual!=null and visual.mesh.get_surface_count()==3,"shaft mesh "+str(lift.data.id))
  for stop in lift.doors:
   record(stop.get_meta("panels").size()==2 and stop.get_meta("panel_colliders").size()==2,"landing "+str(lift.data.id))
   landings+=1
  record(shaft.get_node_or_null("ShaftRoofCollision")!=null,"shaft roof "+str(lift.data.id))
  shafts+=1
 var runtime=load("res://world_stream_v30.gd").new()
 runtime.definitions=game.read_json("res://assets/v30/world/index.json").zones
 runtime.prepare_source_routes(game)
 runtime.stations.setup()
 var cooked:=FileAccess.open_compressed("res://assets/v43/stream/world-routes.dat",FileAccess.READ,FileAccess.COMPRESSION_ZSTD).get_var(false) as Dictionary
 for cell:Dictionary in runtime.definitions:
  var path:String=runtime.scene_path(cell)
  record(cooked.paths[cell.id]==path,"route "+str(cell.id))
  record(cooked.safe.has(cell.id)==runtime.safe_cells.has(cell.id),"cleanup "+str(cell.id))
 var aliases:=0
 var mismatch:=0
 var native_paths:Dictionary={}
 for station:Dictionary in runtime.stations.stations.values():
  for id:String in station.tiles:
   var row:Array=station.tiles[id]
   if not native_paths.has(row[0]):native_paths[row[0]]=FileAccess.get_sha256(row[0])
   if row[0]!=cooked.paths[id] or native_paths[row[0]]!=row[1]:mismatch+=1
   aliases+=1
 record(mismatch==0,"station source lookup mismatches")
 record(door_count==905 and shafts==21 and landings==98,"unexpected inventory")
 var receipt={"doors":door_count,"door_batches":staff.batches.get_child_count(),"visual_transforms_checked":render_transforms,"max_transform_error_m":maximum,"shafts":shafts,"landing_doors":landings,"world_native_routes":runtime.definitions.size(),"station_source_paths":aliases,"station_mismatches":mismatch,"failures":failed,"rendering_driver":RenderingServer.get_video_adapter_name()}
 print("V43_INSTALLATION_AUDIT ",JSON.stringify(receipt))
 runtime.free();game.free()
 quit(0 if failed.is_empty() else 2)
