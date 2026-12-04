extends "res://authoring/v43/horology/bake.gd"
const ORIGIN := "res://assets/v31/world/c72169aa67e05357/event_0_0_0.scn"
const FAIR := "res://assets/v44/architecture/event_0_0_0.scn"
const LINK := "res://assets/v44/passages/"
const LIBRARY := "res://assets/v44/architecture/"
var designs := {}
var bridges:Array=[]
var booth_rows:Array[StaticBody3D]=[]
var collected:Dictionary={}

func _initialize()->void:
 build.call_deferred()

func save_resource(res:Resource,path:String)->void:
 var error:=ResourceSaver.save(res,path,ResourceSaver.FLAG_COMPRESS)
 if error!=OK:
  push_error("Save failed %d %s"%[error,path]);quit(1)

func make_materials()->void:
 for key:String in ["metal","wood","lens","patina"]:
  var m:=StandardMaterial3D.new()
  m.vertex_color_use_as_albedo=true
  m.vertex_color_is_srgb=true
  m.roughness={"wood":.59,"metal":.37,"lens":.42,"patina":.63}[key]
  if key=="metal":m.metallic=.56
  if key=="wood":
   m.albedo_texture=load("res://assets/v10/wood-oak.png")
   m.albedo_color=Color(1.42,1.42,1.42)
   m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
  if key=="metal":
   m.normal_enabled=true
   m.normal_texture=load("res://assets/v43/horology/brushed.res")
   m.normal_scale=.28
  if key=="patina":m.metallic=.27
  if key=="lens":
   m.emission_enabled=true;m.emission=Color("#ffe0af");m.emission_energy_multiplier=.73
  var path:=LIBRARY+key+".tres"
  save_resource(m,path);materials[key]=load(path)

func bridge_scene(record:Dictionary, mesh:ArrayMesh)->void:
 var holder:=Node3D.new()
 holder.name=str(record.id).replace("-","_")
 var part:=MeshInstance3D.new()
 own(holder,part,holder,"Joinery")
 part.mesh=mesh
 part.position=Vector3(record.pos[0],record.pos[1],record.pos[2])
 part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
 var box:=part.transform*mesh.get_aabb()
 var packed:=PackedScene.new()
 assert(packed.pack(holder)==OK)
 var path:=LINK+str(record.id)+".scn"
 save_resource(packed,path)
 var c:=box.get_center()
 bridges.append([path,c.x,c.y,c.z,Vector2(box.size.x,box.size.z).length()*.5+.12,box.size.y*.5+.12,0.])
 holder.free()

func replace_geometry(node:MultiMeshInstance3D,mesh:Mesh)->void:
 var mm:=node.multimesh
 # Each node owns its own instance-buffer layout, including original transforms.
 mm.mesh=mesh
 mm.custom_aabb=AABB()
 node.custom_aabb=AABB()

func lower_ceramic_joinery(mesh:Mesh)->ArrayMesh:
 var result:=ArrayMesh.new()
 for surface in mesh.get_surface_count():
  var tool:=SurfaceTool.new()
  var data:=mesh.surface_get_arrays(surface)
  var verts:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
  var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX]
  if indices.is_empty():
   indices.resize(verts.size())
   for i in indices.size():indices[i]=i
  var keep:=PackedInt32Array()
  for i in range(0,indices.size(),3):
   if maxf(verts[indices[i]].y,maxf(verts[indices[i+1]].y,verts[indices[i+2]].y))<1.50:
    keep.append(indices[i]);keep.append(indices[i+1]);keep.append(indices[i+2])
  if keep.is_empty():continue
  data[Mesh.ARRAY_INDEX]=keep
  tool.create_from_arrays(data)
  result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,tool.commit_to_arrays())
  result.surface_set_material(result.get_surface_count()-1,mesh.surface_get_material(surface))
 return result

func gather_collision(node:MultiMeshInstance3D)->void:
 var mm:=node.multimesh
 var triangles:=mm.mesh.get_faces()
 for i in mm.instance_count:
  var pose:Transform3D=node.global_transform*mm.get_instance_transform(i)
  var closest:StaticBody3D
  var best:=2.4*2.4
  for body in booth_rows:
   var offset:=pose.origin-body.global_position
   var score:=Vector2(offset.x,offset.z).length_squared()
   if score<best:
    closest=body;best=score
  if closest:
   var faces:PackedVector3Array=collected[closest]
   faces.append_array((closest.global_transform.affine_inverse()*pose)*triangles)
   collected[closest]=faces

func build_fair()->void:
 var fair:Node3D=load(ORIGIN).instantiate()
 root.add_child(fair)
 for n in fair.find_children("*","StaticBody3D",true,false):
  if str(n.name).begins_with("AICHI-") or n.name==&"V22-AICHI-ENTRY-PORTAL":
   booth_rows.append(n)
   collected[n]=PackedVector3Array()
 assert(booth_rows.size()==10)
 var ceramic_roof:MultiMeshInstance3D
 for node in fair.find_children("*","MultiMeshInstance3D",true,false):
  var no:=int(str(node.name).get_slice("_",2))
  match no:
   8735,8774:replace_geometry(node,designs.market_frame)
   8737,8776,8783:replace_geometry(node,designs.market_eaves)
   8736,8775,8784,8953,8955:
    node.free();continue
   8781:replace_geometry(node,lower_ceramic_joinery(node.multimesh.mesh))
   8954:replace_geometry(node,designs.market_entry)
  if no==8783:ceramic_roof=node
  # Loose sweets, dishes and cookware sit on a solid top. Keep the structure,
  # counters, display glazing and joinery in collision, not thousands of food faces.
  if no in [8735,8737,8738,8739,8740,8774,8776,8777,8778,8779,8781,8782,8783]:gather_collision(node)
  if no==8954:
   var body:=booth_rows.filter(func(x):return x.name==&"V22-AICHI-ENTRY-PORTAL")[0] as StaticBody3D
   var pose:Transform3D=body.global_transform.affine_inverse()*node.global_transform*node.multimesh.get_instance_transform(0)
   collected[body]=pose*node.multimesh.mesh.get_faces()
 assert(ceramic_roof!=null)
 var frame:=MultiMeshInstance3D.new()
 own(ceramic_roof.get_parent(),frame,fair,"SetoWorkshopStandards")
 frame.multimesh=ceramic_roof.multimesh.duplicate()
 frame.visibility_range_end=ceramic_roof.visibility_range_end
 replace_geometry(frame,designs.market_frame)
 gather_collision(frame)
 var booth_types:={}
 var design:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://source/v25/commons.json"))
 for place:Dictionary in design.instances:booth_types[place.id]=place.model
 var shared:={}
 for body in booth_rows:
  var type_:String=booth_types.get(str(body.name),str(body.name))
  if not shared.has(type_):
   var collision:=ConcavePolygonShape3D.new()
   var faces:PackedVector3Array=collected[body]
   assert(faces.size()>20)
   collision.set_faces(faces);collision.backface_collision=true
   shared[type_]=collision
  body.find_children("*","CollisionShape3D",true,false)[0].shape=shared[type_]
 print("Fair booth and portal physics shapes ",shared.size())
 for node in fair.find_children("*","MeshInstance3D",true,false):
  var no:=int(str(node.name).get_slice("_",2))
  if no>=8970 and no<=8978:
   var norm:Vector3=node.basis.z.normalized()
   node.position-=norm*(1.52-(.275 if no==8977 else 1.334))
   node.position.y=.56
  elif no==9003:
   node.position=Vector3(1.64,2.22,-5.051)
   node.scale*=.3
 var pack:=PackedScene.new()
 assert(pack.pack(fair)==OK)
 save_resource(pack,FAIR)
 fair.free()

func build()->void:
 stage=OS.get_cmdline_user_args()[0]
 make_materials()
 var rows:Array=JSON.parse_string(FileAccess.get_file_as_string(stage.path_join("workshop.json")))
 for record:Dictionary in rows:
  var mesh:=model(record)
  if record.id.begins_with("market_"):designs[record.id]=mesh
  else:bridge_scene(record,mesh)
 var f:=FileAccess.open(LINK+"index.json",FileAccess.WRITE)
 f.store_string(JSON.stringify(bridges));f.close()
 build_fair()
 print("V44_ARCHITECTURE ",bridges.size()," passage sections; nine counter roofs and one side header, with matching collision")
 quit()
