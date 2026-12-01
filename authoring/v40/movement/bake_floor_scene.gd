extends SceneTree
# Developer-side bake. No triangulation, solid reconstruction or rail generation
# is performed during player streaming.
var finishes:Dictionary={}
var local_finish:Dictionary={}
var fascia_mat:StandardMaterial3D
var shoe_mat:StandardMaterial3D
var pane_mat:StandardMaterial3D
var cap_mat:StandardMaterial3D
var site:=Node3D.new()
var tools:Array=[]
var counts:PackedInt32Array=[]
var collision:=PackedVector3Array()
var anchor:Vector3
func _initialize()->void:call_deferred("bake")
func metal(tint:String,metallic:float,roughness:float)->StandardMaterial3D:
 var mat:=StandardMaterial3D.new();mat.albedo_color=Color(tint);mat.metallic=metallic;mat.roughness=roughness
 mat.cull_mode=BaseMaterial3D.CULL_DISABLED
 return mat
func point(xz:Array,h:float)->Vector3:return Vector3(xz[0],h,xz[1])-Vector3(anchor.x,0.,anchor.z)
func tri(k:int,a:Vector3,b:Vector3,c:Vector3,collides:bool=true)->void:
 var st:SurfaceTool=tools[k]
 var normal:Vector3=(c-a).cross(b-a).normalized()
 if normal.is_zero_approx():return
 counts[k]+=1
 for v:Vector3 in [a,b,c]:
  var pos:=v
  var xz:=Vector2(v.x+anchor.x,v.z+anchor.z)
  var uv:=xz
  if k==0 and not local_finish.is_empty():
   var m:Array=local_finish.uv_xz_affine
   uv=Vector2(xz.x*m[0][0]+xz.y*m[1][0]+m[2][0],xz.x*m[0][1]+xz.y*m[1][1]+m[2][1])
  if k in [0,1] and not local_finish.is_empty() and absf(v.y-.005)<.0001:
   pos.y=float(local_finish.height_m)
  st.set_normal(normal);st.set_uv(uv);st.add_vertex(pos)
 if collides:collision.append_array(PackedVector3Array([a,b,c]))
func quad(k:int,a:Vector3,b:Vector3,c:Vector3,d:Vector3,collides:bool=true)->void:
 tri(k,a,b,c,collides);tri(k,a,c,d,collides)
func prism(k:int,a:Vector3,b:Vector3,width:float,bottom:float,top:float,collides:bool=true)->void:
 var normal:Vector3=Vector3.UP.cross((b-a).normalized())*width*.5
 var p:=a+normal;var q:=b+normal
 var r:=b-normal;var s:=a-normal
 var lo:=Vector3.UP*bottom;var hi:=Vector3.UP*top
 quad(k,p+hi,q+hi,r+hi,s+hi,collides)
 quad(k,s+lo,r+lo,q+lo,p+lo,collides)
 for edge:Array in [[p,q],[q,r],[r,s],[s,p]]:
  quad(k,edge[0]+lo,edge[1]+lo,edge[1]+hi,edge[0]+hi,collides)
func add_row(row:Dictionary)->void:
 var body:=StaticBody3D.new()
 body.name="Station_"+str(row.id)
 body.position=Vector3(row.anchor[0],row.y,row.anchor[1]);anchor=body.position
 site.add_child(body);body.owner=site
 local_finish=finishes.get(row.id,{})
 assert(row.floor.is_empty() or not local_finish.is_empty())
 var floor_material:Material=load(local_finish.material) if not local_finish.is_empty() else fascia_mat
 var mats:Array=[floor_material,fascia_mat,shoe_mat,pane_mat,cap_mat]
 tools=[];counts=PackedInt32Array([0,0,0,0,0])
 collision=PackedVector3Array()
 for mat:Material in mats:
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(mat);tools.append(st)
 for face:Array in row.floor:
  var a:=point(face[0],.005);var b:=point(face[1],.005);var c:=point(face[2],.005)
  tri(0,a,b,c)
  var thick:=Vector3.DOWN*.235
  tri(1,a+thick,c+thick,b+thick)
 for face:Array in row.get("finish_only",[]):
  tri(0,point(face[0],.005),point(face[1],.005),point(face[2],.005),false)
 for t:Array in row.get("lap",[]):
  tri(0,point(t[0],-.008),point(t[1],-.008),point(t[2],-.008))
 for contour:Array in row.fascia:
  for i in range(contour.size()-1):
   var a:=point(contour[i],.005);var b:=point(contour[i+1],.005)
   quad(1,a,b,b+Vector3.DOWN*.235,a+Vector3.DOWN*.235)
 for edge:Array in row.guard:
  var a:=point(edge[0],0.);var b:=point(edge[1],0.)
  # Aluminium base shoe, continuous laminated safety glass and brushed cap.
  # Narrow end-caps and rubber-lined expansion joints end at the posts.
  prism(2,a,b,.108,.003,.114)
  prism(3,a,b,.025,.112,1.048)
  prism(4,a,b,.067,1.048,1.094)
  var axis:Vector3=(b-a).normalized()
  var count:=maxi(1,ceili(a.distance_to(b)/1.72))
  for i in count:
   var endpoint:=a.lerp(b,float(i)/count)
   prism(2,endpoint-axis*.013,endpoint+axis*.013,.040,.112,1.048,false)
 var mesh:=ArrayMesh.new()
 for i in tools.size():
  if counts[i]==0:continue
  var st:SurfaceTool=tools[i]
  if i==0:st.generate_tangents()
  st.index();st.commit(mesh)
 var instance:=MeshInstance3D.new()
 instance.name="SlabSoffitAndGuard"
 instance.mesh=mesh;instance.visibility_range_end=190.;instance.visibility_range_end_margin=15.
 body.add_child(instance);instance.owner=site
 var solid:=ConcavePolygonShape3D.new();solid.backface_collision=true
 solid.set_faces(collision)
 var shape:=CollisionShape3D.new();shape.shape=solid
 body.add_child(shape);shape.owner=site
func bake()->void:
 finishes=JSON.parse_string(FileAccess.get_file_as_string("res://source/v40_stream/es_floor_finishes.json"))
 fascia_mat=metal("#c6c5be",.09,.70)
 shoe_mat=metal("#37464a",.61,.32)
 cap_mat=metal("#9babad",.69,.28)
 pane_mat=metal("#9cbab8",.03,.19);pane_mat.albedo_color=Color(.53,.72,.72,.28)
 pane_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
 site.name="EscalatorFloorRepairs"
 var data:Array=JSON.parse_string(FileAccess.get_file_as_string("res://source/v40_stream/es_floor_surfaces.json"))
 for row:Dictionary in data:add_row(row)
 var pack:=PackedScene.new()
 if pack.pack(site)!=OK:quit(2);return
 var error:=ResourceSaver.save(pack,"res://assets/v40/stream/es_floor_sleeves.scn",ResourceSaver.FLAG_COMPRESS)
 print("BAKED_ES_FLOORS ",data.size()," ERROR ",error)
 site.free();quit(error)
