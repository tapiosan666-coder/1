extends SceneTree
## Check ground, standing room, and traversable edges in the streamed mall's physics world.
func _initialize()->void:call_deferred("run")
func run()->void:
 var args=OS.get_cmdline_user_args()
 var tiles:Array=JSON.parse_string(FileAccess.get_file_as_string(args[0])).tiles
 var g=load("res://main.tscn").instantiate()
 root.add_child(g)
 while g.results.is_empty():await process_frame
 g.player.set_physics_process(false);g.shoppers_v18.set_enabled(false,true)
 var stream=g.get_node("V30_Runtime")
 stream.stream_ready=false
 var districts=g.get_node_or_null("V37_Districts")
 var space:PhysicsDirectSpaceState3D=g.player.get_world_3d().direct_space_state
 var excluded:Array[RID]=[g.player.get_rid()]
 var stand:=PhysicsShapeQueryParameters3D.new();var capsule:=CapsuleShape3D.new()
 capsule.radius=.34;capsule.height=1.70;stand.shape=capsule;stand.exclude=excluded;stand.collision_mask=1;stand.margin=.01
 var footprint:=PhysicsRayQueryParameters3D.new();footprint.collision_mask=1;footprint.exclude=excluded
 var all_flat=0
 for idx in tiles.size():
  var t:Dictionary=tiles[idx]
  var dst:String=args[1]+"/"+str(idx)+".json"
  if FileAccess.file_exists(dst):continue
  var center:Vector3=g.v3(t.centre);g.player.position=center+Vector3.UP*.02;stream.prepare_position(g.player.position)
  if districts!=null:
   districts.schedule(g.player.position)
   while not districts.queue.is_empty():districts.tick()
  if g.get_node_or_null("V31_Sales")!=null:g.get_node("V31_Sales").update_near()
  await physics_frame
  var accepted:Array=[]
  var base:Vector3=g.v3(t.base);var step:float=t.grid
  for ij:Array in t.cells:
   var q:=base+Vector3(ij[0]*step,0,ij[1]*step)
   footprint.from=q+Vector3.UP*1.05;footprint.to=q-Vector3.UP*.25
   var hit:=space.intersect_ray(footprint)
   if hit.is_empty() or hit.normal.y<.97 or absf(hit.position.y-base.y)>.18:continue
   q.y=hit.position.y;stand.transform=Transform3D(Basis.IDENTITY,q+Vector3.UP*.89);stand.motion=Vector3.ZERO
   if not space.intersect_shape(stand,1).is_empty():continue
   var edges:=0
   for a in 2:
    var direction:=Vector3.RIGHT if a==0 else Vector3.BACK
    stand.motion=direction*step
    var sweep:=space.cast_motion(stand)
    if sweep[0]<.998:continue
    var mid:=q+stand.motion*.5
    footprint.from=mid+Vector3.UP*.24;footprint.to=mid-Vector3.UP*.25
    var floor_hit:=space.intersect_ray(footprint)
    if not floor_hit.is_empty() and floor_hit.normal.y>.95:edges|=1<<a
   accepted.append([ij[0],ij[1],snappedf(q.y,.001),edges])
  var file:=FileAccess.open(dst,FileAccess.WRITE);file.store_string(JSON.stringify(accepted));file.close();all_flat+=accepted.size()
  if idx%35==0:print("IDENTITY_SURVEY ",idx,"/",tiles.size()," floor ",t.level," candidates ",all_flat)
 g.queue_free();await process_frame;quit()
