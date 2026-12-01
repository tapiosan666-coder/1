extends SceneTree
## Checks runtime pose playback and packed ID coverage. Positions are local to an isolated test scene.
func _initialize()->void:call_deferred("run")
func run()->void:
 var rows:Array=JSON.parse_string(FileAccess.get_file_as_string("res://source/v19/shoppers.json")).people
 var passed:=0
 var frames_by_family:Dictionary={}
 var failures:Array=[]
 var part:Script=load("res://shopper_actor_v20.gd")
 var expressions:Dictionary={}
 var frames:Array=[]
 var clips:=["Idle","Walk","Browse","SitIdle","SitDown","StandUp","Pivot"]
 for original:Dictionary in rows:
  var d:=original.duplicate(true)
  d.p=[0.,0.,0.];d.erase("seat_body");d.erase("seat_cycle");d.erase("browse_cycle")
  var a=part.new();root.add_child(a);a.setup_streamed(null,d,true);a.set_physics_process(false)
  var id:=str(d.id)
  if a.proxy.mesh==null or a.proxy.surface.get_shader_parameter("pose_palette")==null or a.rig!=null:
   failures.append(id+": incomplete lightweight residency")
  else:passed+=1
  var family:String=a.proxy.family
  if not frames_by_family.has(family):
   var frame_set:Dictionary={}
   for clip:String in clips:
    a.proxy.sample(clip,.6,.25,false)
    frame_set[clip]=a.proxy.last_frame.x
   frames_by_family[family]=frame_set
   a.install_detail()
   if a.rig==null or a.proxy_pivot.visible:failures.append(id+": failed near mount")
   if a.female!=null:
    for key in a.female.expression_data:
     a.female.set_expression(key,true)
     var magnitude:=0.
     for m:MeshInstance3D in a.female.face_meshes:
      for i in m.mesh.get_blend_shape_count():magnitude+=absf(m.get_blend_shape_value(i))
     expressions[key]=magnitude
    for clip in clips:
     a.female.deterministic_pose(clip,.33,.23)
     frames.append({"requested":clip,"actual":a.female.animation.current_animation})
   a.discard_detail()
   if a.rig!=null or not a.proxy_pivot.visible:failures.append(id+": failed demotion")
  a.free()
 var f:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
 f.store_string(JSON.stringify({"configured_records":rows.size(),"valid_single_draw_mesh_and_palette":passed,"failures":failures,"native_animation_state":frames,"distant_clip_frame_entries":frames_by_family,"reference_expression_weight_sums":expressions,"human":false}, " "))
 f.close()
 for n in 6:await process_frame
 quit(1 if not failures.is_empty() else 0)
