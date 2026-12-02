extends SceneTree
## Triangular render geometry against the complete live ES definition; this test derives
## passenger-space samples from the same normalised axis and endpoints as the ride.
func _initialize():call_deferred("run")
func run():
 var stage=OS.get_cmdline_user_args()[0]
 var catalog=JSON.parse_string(FileAccess.get_file_as_string("res://assets/v41/landmarks/index.json"))
 var banks=JSON.parse_string(FileAccess.get_file_as_string(stage.path_join("active-es.json")))
 var items:Array=[]
 for row in catalog:
  var obj=load(row[0]).instantiate()
  var model=obj.get_node("Architecture/Craft")
  var mesh=TriangleMesh.new();mesh.create_from_faces(model.mesh.get_faces())
  var t:Transform3D=model.get_parent().transform
  items.append({"id":obj.name,"box":t*model.mesh.get_aabb(),"tree":mesh,"inv":t.affine_inverse()})
  obj.free()
 var results=[];var collision_hits=[]
 for b in banks:
  var u=Vector3(b.u[0],0,b.u[1]).normalized();var side=Vector3(u.z,0,-u.x)
  var base=Vector3(b.c[0],float(b.get("low_y",b.c[1])),b.c[2]);var half:float=b.run_m*.5
  var box=AABB(base-u*(half+1.4),Vector3.ZERO)
  box=box.expand(base+u*(half+1.4)+Vector3.UP*(b.rise_m+1.92)).grow(.73)
  var count=0;var seen:Array=[]
  for s in items:
   if not box.grow(.04).intersects(s.box):continue
   seen.append(s.id)
   var steps=ceili((b.run_m+2.6)/.17)
   for k in steps+1:
    var dist:float=-half-1.3+(b.run_m+2.6)*k/steps
    var y:float=b.rise_m*clampf((dist+half)/b.run_m,0,1)
    for x:float in [-.54,-.27,0,.27,.54]:
     var eye=base+u*dist+side*x+Vector3.UP*(y+.035)
     var top=eye+Vector3.UP*1.89
     if not s.box.grow(.02).intersects_segment(eye,top):continue
     count+=1
     if not s.tree.intersect_segment(s.inv*eye,s.inv*top).is_empty():
      collision_hits.append({"bank":b.id,"geometry":s.id,"x":eye.x,"y":eye.y,"z":eye.z});break
  results.append({"bank":b.id,"nearby_landmarks":seen,"narrow_phase_probes":count})
 var data={"active_es_count":banks.size(),"cells":catalog.size(),"width_tested_m":1.08,"standing_height_tested_m":1.925,"sample_spacing_max_m":.17,"banks":results,"visual_intrusions":collision_hits}
 var f=FileAccess.open(stage.path_join("machine-clearance.json"),FileAccess.WRITE);f.store_string(JSON.stringify(data));f.close()
 print("LIVE BANK PASSENGER CLEARANCE ",banks.size()," / ",items.size()," / hits ",collision_hits.size());quit()
