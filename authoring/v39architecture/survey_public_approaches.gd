extends SceneTree
var game:Node3D
var stream:Node
var space:PhysicsDirectSpaceState3D
var ignore:Array[RID]=[]
var last:=Vector3.INF
var walls:Array=[]
var output:Array=[]
var wall_cache:Dictionary={}
func _initialize()->void:call_deferred("run")
func ray(a:Vector3,b:Vector3)->Dictionary:return space.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1,ignore))
func location(p:Vector3)->void:
 if p.distance_squared_to(last)>18.*18. or absf(p.y-last.y)>.7:
  game.player.position=p;stream.prepare_position(p);await physics_frame;last=p;wall_cache.clear()
func three(a:Vector3)->Array:return [snappedf(a.x,.001),snappedf(a.y,.001),snappedf(a.z,.001)]
func collect_wall(p:Vector3)->Array:
 var key:=Vector3i(floori(p.x/12.),roundi(p.y),floori(p.z/12.))
 if wall_cache.has(key):return wall_cache[key]
 var matches: Array=[]
 var region:=AABB(p-Vector3(17.,1.,17.),Vector3(34.,6.,34.))
 for node:MeshInstance3D in game.find_children("*","MeshInstance3D",true,false):
  if node.mesh==null or not node.is_visible_in_tree() or node.mesh.get_surface_count()!=1:continue
  var bounds:AABB=node.global_transform*node.get_aabb()
  if bounds.size.y<1.7 or not bounds.intersects(region):continue
  var mat:=node.get_active_material(0)
  var opaque:=false
  if mat is ShaderMaterial and mat.shader!= null:opaque="wall_finish" in mat.shader.resource_path
  if mat is StandardMaterial3D:opaque=mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and not mat.emission_enabled and mat.albedo_texture==null and mat.shading_mode!=BaseMaterial3D.SHADING_MODE_UNSHADED
  if mat is ShaderMaterial and mat.shader!=null and "surface_v" in mat.shader.resource_path:
   var tex=mat.get_shader_parameter("colour_map")
   if tex is Texture2D:
    for keyword:String in ["plaster","wall","brick","concrete","stucco","limestone"]:
     if keyword in tex.resource_path:opaque=true
  if mat is StandardMaterial3D and mat.albedo_texture!=null and mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED:
   for keyword:String in ["plaster","wall","brick","concrete","stucco","limestone"]:
    if keyword in mat.albedo_texture.resource_path:opaque=true
  if opaque:matches.append({"mesh":node,"bb":bounds})
 wall_cache[key]=matches
 return matches
func surface_hit(p:Vector3,n:Vector3,surfaces:Array)->bool:
 for s:Dictionary in surfaces:
  if not s.bb.grow(.025).has_point(p):continue
  if not s.has("tri"):
   var face:PackedVector3Array=s.mesh.mesh.get_faces()
   if face.is_empty():continue
   var tri:=TriangleMesh.new();tri.create_from_faces(face);s.tri=tri
  var inv:Transform3D=s.mesh.global_transform.affine_inverse()
  var h:Dictionary=s.tri.intersect_segment(inv*(p+n*.067),inv*(p-n*.067))
  if not h.is_empty() and (s.mesh.global_transform*h.position).distance_to(p)<.046:return true
 return false
func column(p:Vector3,n:Vector3,mats:Array,check_mesh:bool)->bool:
 for y:float in [.49,1.18,1.98,2.57,3.04]:
  var q:=p+Vector3.UP*y
  var result:=ray(q+n*.22,q-n*.15)
  if result.is_empty() or result.normal.dot(n)<.965 or result.position.distance_to(q)>.065:return false
  if check_mesh and not surface_hit(result.position,n,mats):return false
 return true
func run()->void:
 RenderingServer.set_render_loop_enabled(false)
 game=load("res://main.tscn").instantiate();root.add_child(game)
 while game.results.is_empty():await process_frame
 stream=game.get_node("V30_Runtime");stream.stream_ready=false
 game.player.set_physics_process(false);game.shoppers_v18.set_enabled(false,true)
 ignore.append(game.player.get_rid());space=game.player.get_world_3d().direct_space_state
 var dir:String=OS.get_cmdline_user_args()[0]
 var rows:Array=game.read_json("res://source/v36/public-courts.json")
 for s:Dictionary in rows:
  if s.get("link","")!="":continue
  var y:float=s.p[1];var eye:Vector3=game.v3(s.eye);var base:=Vector3(eye.x,y,eye.z)
  await location(base)
  for k in 20:
   var angle:=TAU*float(k)/20.;var dir2:=Vector3(cos(angle),0,sin(angle))
   var h:=ray(eye,eye+dir2*22)
   if h.is_empty() or absf(h.normal.y)>.03 or not str(h.collider.name).begins_with("WorldCollision_"):continue
   var wp:=Vector3(h.position.x,y,h.position.z);var n:Vector3=h.normal.normalized();var tangent:=Vector3.UP.cross(n)
   var materials:=collect_wall(wp)
   if not column(wp,n,materials,true):continue
   var ends:Array[float]=[]
   for side:float in [-1.,1.]:
    var edge:=0.
    for j in range(1,20):
     var u:float=side*j*.64
     if not column(wp+tangent*u,n,materials,true):break
     edge=u
    ends.append(edge)
   var w:=ends[1]-ends[0]-.25
   if w<3.1:continue
   var c:=wp+tangent*(ends[0]+ends[1])*.5
   walls.append([s.wing,s.floor,y,snappedf(c.x,.001),snappedf(c.z,.001),snappedf(atan2(n.x,n.z),.00001),snappedf(w,.001),.49,3.04,absi((str(s.zone)+str(k)).hash())%1000000,"public-approach"])
  var f:=FileAccess.open(dir+"/court-facades.json",FileAccess.WRITE);f.store_string(JSON.stringify(walls));f.close()
 print("ARCHITECTURAL RETURNS ",walls.size());game.queue_free();await process_frame;quit()
