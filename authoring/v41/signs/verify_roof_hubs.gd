extends SceneTree
# Dummy cannot read MultiMesh transforms. Run this verification with a real renderer.
const Bake=preload("res://authoring/v41/signs/bake_roof_hubs.gd")
func data(path):return JSON.parse_string(FileAccess.get_file_as_string(path))
func _initialize():call_deferred("run")
func run():
 if RenderingServer.get_video_adapter_name().is_empty():quit(2);return
 var plans=data(Bake.AREA+"mounts.json")
 var stream=preload("res://world_stream_v30.gd").new()
 stream.definitions=data("res://assets/v30/world/index.json").zones
 stream.cleaned_namespace=data("res://source/v40_stream/clean.json").namespace
 stream.clean_proof=data("res://source/v40_stream/clean.json").rows
 stream.shell_overrides=data("res://assets/v40/stream/world-overrides.json")
 stream.movement_cells=data("res://assets/v40/stream/es_cells/index.json")
 stream.corrected_roof_cells=data(Bake.AREA+"cells.json")
 for r in data("res://source/v33/prepared-world.json").rows:stream.prepared_world[r.id]=r.path
 var scene:=Node3D.new();root.add_child(scene)
 for d:Dictionary in stream.definitions:
  var near:=false
  for h in plans:
   if absf((d.x+.5)*48.-h.old[0])<43. and absf((d.z+.5)*48.-h.old[2])<43.:near=true;break
  if near and (d.tier=="physics" or stream.corrected_roof_cells.has(d.id)):
   scene.add_child(load(stream.scene_path(d)).instantiate())
 for row in data(Bake.AREA+"index.json"):scene.add_child(load(row[0]).instantiate())
 var car:Dictionary={}
 for lift in data("res://source/elevators-v7.json"):car[lift.id]=lift
 for i in 4:await physics_frame
 var world=scene.get_world_3d().direct_space_state
 var pins=preload("res://map_v7.gd").roof_seats_on_map()
 var checks:Array=[]
 var overall:=true
 var labels=scene.find_children("*","Label3D",true,false)
 var assemblies=scene.find_children("*","MultiMeshInstance3D",true,false)
 for r in plans:
  var n:=Vector3(r.normal[0],0,r.normal[1])
  var p:=Vector3(r.position[0],16.4,r.position[2]);var board:=p-n*.49+Vector3.UP*2.2
  var old:=Vector3(r.old[0],16.4,r.old[2])+Vector3.UP*2.2+Vector3(r.old_n[0],0,r.old_n[1])*.4
  var moved:=0;var residual:=0;var grounded:=0;var label_ok:=false
  for mm in assemblies:
   var multi:MultiMesh=mm.multimesh
   var key:=multi.mesh.resource_path.get_file().get_basename()
   if key not in [Bake.BOARD,Bake.POST]:continue
   for i in multi.instance_count:
    var t:Transform3D=mm.global_transform*multi.get_instance_transform(i)
    var expected:=board if key==Bake.BOARD else board-Vector3.UP*1.22
    if t.origin.distance_to(expected)<.90:
     moved+=1
     if key==Bake.POST:
      var foot:=t.origin-Vector3.UP*.98
      var hit:Dictionary=world.intersect_ray(PhysicsRayQueryParameters3D.create(foot+Vector3.UP*.1,foot-Vector3.UP*.1,1))
      if not hit.is_empty() and hit.normal.y>.96:grounded+=1
    if t.origin.distance_to(old if key==Bake.BOARD else old-Vector3.UP*1.22)<.90:residual+=1
  for label in labels:
   if not label.text.contains(r.core):continue
   if label.global_position.distance_to(board)<.02 and label.text.contains(r.arrow):label_ok=true
   if label.global_position.distance_to(old)<.02:residual+=1
  var pin:Array=pins[r.id].point
  var map_ok:bool=Vector2(pin[0]+429.,pin[1]-46.).distance_to(Vector2(p.x,p.z))<.02
  var route:=preload("res://authoring/v41/signs/roof_lobby_route.gd").route(world,p,n,car["C-"+str(r.core)])
  var route_ok:bool=route.size()>1 and preload("res://authoring/v41/signs/roof_lobby_route.gd").arrow(route,n)==r.arrow
  var passed:bool=moved==3 and residual==0 and grounded==2 and label_ok and map_ok and route_ok
  overall=overall and passed
  checks.append({"core":r.core,"new_panel_and_two_posts":moved,"old_parts":residual,"feet_on_actual_RF":grounded,"sign_text":label_ok,"map_pin":map_ok,"walkable_EV_route_m":r.route_m,"route_first_turn_matches":route_ok,"pass":passed})
 var out=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
 out.store_string(JSON.stringify({"pass":overall,"checks":checks,"human_operation":false}," "));out.close()
 print("Roof rest checks ",overall)
 scene.free();stream.free();quit(0 if overall else 1)
