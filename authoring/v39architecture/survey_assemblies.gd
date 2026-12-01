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
 for node:MeshInstance3D in stream.find_children("*","MeshInstance3D",true,false):
  if node.mesh==null or not node.is_visible_in_tree() or node.mesh.get_surface_count()!=1:continue
  var bounds:AABB=node.global_transform*node.get_aabb()
  if bounds.size.y<1.7 or not bounds.intersects(region):continue
  var mat:=node.get_active_material(0)
  var opaque:=false
  if mat is ShaderMaterial and mat.shader!= null:opaque="wall_finish" in mat.shader.resource_path
  if mat is StandardMaterial3D:opaque=mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and not mat.emission_enabled and mat.albedo_texture==null and mat.shading_mode!=BaseMaterial3D.SHADING_MODE_UNSHADED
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
 var args:=OS.get_cmdline_user_args();var path:String=args[0]+"/"
 var assigned:={}
 var site_rows:Array=JSON.parse_string(FileAccess.get_file_as_string(path+"landmark-sites.json"))
 for s:Array in site_rows:
  var kind:String=s[0];var zone:String=s[2];var pos:=Vector3(s[3],s[5],s[4]);var basis:=Basis(Vector3.UP,float(s[6]))
  if assigned.has(zone):continue
  await location(pos)
  var mounts:Array[float]=[]
  if kind=="atrium" or kind=="bridge":
   var w:=2.65 if kind=="atrium" else 1.10
   var d:=.99 if kind=="atrium" else 1.56
   for x:float in [-w,w]:
    for z:float in [-d,d]:
     var q:=pos+basis*Vector3(x,0,z)
     var h:=ray(q+Vector3.UP*(4.5 if kind=="atrium" else 2.85),q+Vector3.UP*(27. if kind=="atrium" else 6.4))
     if not h.is_empty() and h.normal.y<-.92 and str(h.collider.name).begins_with("WorldCollision_") and (kind!="atrium" or h.position.y-pos.y>10.2):
      mounts.append(snappedf(h.position.y,.001))
   if mounts.size()!=4 or mounts.max()-mounts.min()>.36:continue
   assigned[zone]=true;output.append(s+[mounts])
  else:
   # Footings remain inside the existing bench collision footprint. Reject overhanging decks, fixtures and sky obstruction.
   var safe:=true
   for x:float in [-1.69,-.50,.68]:
    for z:float in [-.64,.0,1.02]:
     var q:=pos+basis*Vector3(x,0,z)
     if not ray(q+Vector3.UP*1.82,q+Vector3.UP*14.).is_empty():safe=false;break
    if not safe:break
   if safe:output.append(s+[[]])
 print("LANDMARK AND WEATHER SHELTER SUPPORTS ",output.size())
 var outf:=FileAccess.open(path+"landmarks.json",FileAccess.WRITE);outf.store_string(JSON.stringify(output));outf.close()
 var rows:Array=JSON.parse_string(FileAccess.get_file_as_string(path+"facades.json"))
 for s:Array in rows:
  var p:=Vector3(s[3],s[2],s[4]);var b:=Basis(Vector3.UP,s[5])
  await location(p+b.z)
  var valid:=true
  var count:=ceili(s[6]/1.3)
  for k in count+1:
   var q:=p+b.x*(float(k)/count-.5)*float(s[6])
   if not column(q,b.z,[],false):valid=false;break
  if valid:walls.append(s)
 print("PLAN VERIFIED WALLS ",walls.size())
 # Measure additional wall hosts specifically behind existing public seating, including outdoor building returns.
 var seats:Array=game.read_json("res://source/v38/seating-support.json")
 for s:Array in seats:
  var p:=Vector3(s[3],s[10],s[4]);var b:=Basis(Vector3.UP,s[5]);var n:=b.z
  await location(p+n)
  var middle:=ray(p+Vector3.UP*1.8+n*.4,p+Vector3.UP*1.8-n*5.8)
  if middle.is_empty() or middle.normal.dot(n)<.978:continue
  var at:=Vector3(middle.position.x,p.y,middle.position.z)
  var mats:=collect_wall(p)
  if not column(at,n,mats,true):continue
  var neg:=0.;var pos:=0.
  for sign_x:float in [-1.,1.]:
   for k in range(1,24):
    var offset:float=sign_x*k*.55
    if not column(at+b.x*offset,n,mats,true):break
    if sign_x<0:neg=offset
    else:pos=offset
  var w:=pos-neg-.24
  if w<4.:continue
  var center:=at+b.x*(pos+neg)*.5
  walls.append([s[0],s[1],s[2],snappedf(center.x,.001),snappedf(center.z,.001),s[5],snappedf(w,.001),.48,3.05,absi(str(s[9]).hash())%1000000,"seat-measure"])
 outf=FileAccess.open(path+"surveyed-facades.json",FileAccess.WRITE);outf.store_string(JSON.stringify(walls));outf.close()
 print("MEASURED WALL RESULTS ",walls.size())
 game.queue_free();await process_frame;quit()
