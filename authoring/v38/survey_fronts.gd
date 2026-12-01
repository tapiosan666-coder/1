extends SceneTree
var g
var stream
var space
var eligible: Array
var exclusion:Array[RID]=[]
func _initialize():call_deferred("run")
func as_array(p:Vector3)->Array:return [snappedf(p.x,.001),snappedf(p.y,.001),snappedf(p.z,.001)]
func hit(a:Vector3,b:Vector3)->Dictionary:return space.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1,exclusion))
func collect(origin:Vector3)->void:
 eligible.clear()
 var box:=AABB(origin-Vector3(30.,.28,30.),Vector3(60.,4.28,60.))
 for m:MeshInstance3D in g.find_children("*","MeshInstance3D",true,false):
  if m.mesh==null or not m.is_visible_in_tree():continue
  if not ("shell_" in str(m.get_path()) or "interior_" in str(m.get_path())):continue
  var bb: AABB=m.global_transform*m.get_aabb()
  if bb.size.y<1.08 or not bb.intersects(box) or m.mesh.get_surface_count()!=1:continue
  var mat:=m.get_active_material(0)
  if not is_instance_valid(mat):continue
  if mat is StandardMaterial3D:
   if mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or mat.emission_enabled or mat.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED:continue
  elif mat is ShaderMaterial:
   if "wall" not in str(mat.shader.resource_path).to_lower() and "ALPHA" in mat.shader.code:continue
  else:continue
  eligible.append({"node":m,"bb":bb,"material":mat.resource_path})
func visible_wall(a:Vector3,b:Vector3)->Dictionary:
 var closest:=999.
 var result:={}
 var region:=AABB(a,Vector3.ZERO).expand(b).grow(.02)
 for r:Dictionary in eligible:
  if not r.bb.intersects(region):continue
  if not r.has("tri"):
   var faces:PackedVector3Array=r.node.mesh.get_faces()
   if faces.is_empty():continue
   var tri:=TriangleMesh.new()
   tri.create_from_faces(faces)
   r.tri=tri
  var inverse:Transform3D=r.node.global_transform.affine_inverse()
  var sample:Dictionary=r.tri.intersect_segment(inverse*a,inverse*b)
  if sample.is_empty():continue
  var p:Vector3=r.node.global_transform*sample.position
  var d:=p.distance_to(a)
  if d<closest:
   closest=d
   result={"p":p,"material":r.material,"node":str(r.node.get_path())}
 return result
func plane_candidate(p:Vector3,n:Vector3,width:float,h:float)->Dictionary:
 var side:=Vector3.UP.cross(n)
 var ids:={}
 for x:float in [-.5,-.33,0.,.33,.5]:
  for y:float in [-.5,0.,.5]:
   var q:=p+side*x*width+Vector3.UP*y*h
   var ray:=hit(q+n*.57,q-n*.15)
   if ray.is_empty() or absf(n.dot(ray.position-q))>.06 or ray.normal.dot(n)<.985:return {}
   var visual:=visible_wall(q+n*.15,q-n*.15)
   if visual.is_empty() or absf(n.dot(visual.p-q))>.07:return {}
   ids[visual.material]=true
 return {"p":as_array(p),"n":as_array(n),"width":width,"height":h,"materials":ids.keys(),"physical_and_visual_samples":15}

func run()->void:
 RenderingServer.set_render_loop_enabled(false)
 g=load("res://main.tscn").instantiate();root.add_child(g)
 while g.results.is_empty():await process_frame
 stream=g.get_node("V30_Runtime");stream.stream_ready=false
 g.player.set_physics_process(false);g.shoppers_v18.set_enabled(false,true)
 exclusion=[g.player.get_rid()]
 var racks:Dictionary={}
 for s in g.read_json("res://source/v37/departments.json"):racks[s.id]=s
 var areas:Dictionary={}
 for b in g.read_json("res://source/v17/brands.json"):
  var p:Vector3=g.v3(b.sign_position);var key:=Vector3i(floori(p.x/26.),roundi(p.y),floori(p.z/26.))
  if not areas.has(key):areas[key]=[]
  areas[key].append(b)
 var recorded:Array=[]
 for key in areas:
  var b0:Dictionary=areas[key][0]
  var at:Vector3=g.v3(b0.sign_position);at.y=racks[b0.store_id].y
  g.player.position=at;stream.prepare_position(at)
  await physics_frame
  space=g.player.get_world_3d().direct_space_state
  collect(at)
  for b:Dictionary in areas[key]:
   var s:Dictionary=racks[b.store_id];var n:=Vector3(b.normal[0],0.,b.normal[1]).normalized();var tangent:=Vector3.UP.cross(n)
   var center:Vector3=g.v3(b.sign_position);center.y=float(s.y)+1.58
   for hand:float in [-1.,1.]:
    for delta in [1.4,2.05,2.75,3.65,4.8,6.2,7.8]:
     var middle:Vector3=center+tangent*hand*float(delta)
     var hitmid:=hit(middle+n*.85,middle-n*.65)
     if hitmid.is_empty() or hitmid.normal.dot(n)<.98:continue
     var face:Vector3=hitmid.position
     var done:=false
     for w in [1.24,.59]:
      var full:=plane_candidate(face,n,w,2.84)
      if full.is_empty():continue
      recorded.append([s.id,as_array(face),[n.x,n.z],w,hand])
      done=true;break
     if done:break
 var f:=FileAccess.open("res://source/v38/front-support.json",FileAccess.WRITE);f.store_string(JSON.stringify(recorded));f.close()
 print("OPAQUE FACADE PIERS ",recorded.size());g.queue_free();await process_frame;quit()
