extends SceneTree
const LIB := "res://assets/v43/horology/"
const PACK := "res://assets/v41/landmarks/B_hours_clock.scn"
const INDEX := "res://assets/v41/landmarks/index.json"
var materials := {}
var stage: String

func texture(filename: String, normal_map: bool = false) -> Texture2D:
 var im := Image.load_from_file(stage.path_join(filename+".png"))
 im.generate_mipmaps(normal_map)
 var path := LIB+filename+".res"
 var error := ResourceSaver.save(ImageTexture.create_from_image(im),path,ResourceSaver.FLAG_COMPRESS)
 assert(error==OK)
 return load(path)

func model(key: Dictionary) -> ArrayMesh:
 var mesh := ArrayMesh.new()
 for surface: Array in key.surfaces:
  var f := FileAccess.open(stage.path_join(surface[1]), FileAccess.READ)
  var nv:=f.get_32()
  var ni:=f.get_32()
  var blob:=f.get_buffer(nv*36)
  var v:=PackedVector3Array()
  var n:=PackedVector3Array()
  var uv:=PackedVector2Array()
  var col:=PackedColorArray()
  v.resize(nv);n.resize(nv);uv.resize(nv);col.resize(nv)
  for j in nv:
   var q:=j*36
   v[j]=Vector3(blob.decode_float(q),blob.decode_float(q+4),blob.decode_float(q+8))
   n[j]=Vector3(blob.decode_float(q+12),blob.decode_float(q+16),blob.decode_float(q+20))
   uv[j]=Vector2(blob.decode_float(q+24),blob.decode_float(q+28))
   col[j]=Color8(blob[q+32],blob[q+33],blob[q+34])
  var arr: Array=[]
  arr.resize(Mesh.ARRAY_MAX)
  arr[Mesh.ARRAY_VERTEX]=v;arr[Mesh.ARRAY_NORMAL]=n;arr[Mesh.ARRAY_TEX_UV]=uv
  arr[Mesh.ARRAY_COLOR]=col;arr[Mesh.ARRAY_INDEX]=f.get_buffer(ni*4).to_int32_array()
  # The texture is only on brushed surfaces; supply a real tangent frame.
  var tool:=SurfaceTool.new()
  tool.create_from_arrays(arr)
  tool.generate_tangents()
  mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,tool.commit_to_arrays())
  mesh.surface_set_material(mesh.get_surface_count()-1,materials[surface[0]])
 if key.id=="B_hours_clock":
  preload("res://authoring/v40retail/mesh_lods.gd").append_for_distance(mesh)
 return mesh

func own(parent: Node, child: Node, root_node: Node, label: String) -> void:
 child.name=label
 parent.add_child(child)
 child.owner=root_node

func _initialize() -> void:
 stage=OS.get_cmdline_user_args()[0]
 var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(stage.path_join("geometry.json")))
 var brush:=texture("brushed",true)
 var enamel:=texture("dial")
 for name: String in ["metal","opal","glaze","stone","dial"]:
  var m:=StandardMaterial3D.new()
  m.vertex_color_use_as_albedo=true
  m.vertex_color_is_srgb=true
  m.roughness={"metal":.34,"opal":.32,"glaze":.26,"stone":.75,"dial":.44}[name]
  if name=="metal":
   m.metallic=.59;m.normal_enabled=true;m.normal_scale=.34;m.normal_texture=brush
  if name=="glaze":
   m.clearcoat_enabled=true;m.clearcoat=.28;m.clearcoat_roughness=.25
  if name=="dial":m.albedo_texture=enamel
  if name=="opal":
   m.emission_enabled=true;m.emission=Color("#ffcd9e");m.emission_energy_multiplier=.45
  var path:=LIB+name+".tres"
  if ResourceSaver.save(m,path)!=OK:quit(1);return
  materials[name]=load(path)
 var scene:=Node3D.new();scene.name="B_hours_clock"
 var group:=Node3D.new();own(scene,group,scene,"Architecture");group.position.z=5.51
 var craft:=MeshInstance3D.new();own(group,craft,scene,"Craft");craft.mesh=model(data.case)
 var clock:=Node3D.new();own(group,clock,scene,"Timepiece");clock.set_script(load("res://assets/v41/landmarks/clock.gd"))
 var hour:=model(data.Hour);var minute:=model(data.Minute)
 for ix in 4:
  var face:=Node3D.new()
  own(clock,face,scene,["FaceFront","FaceEast","FaceBack","FaceWest"][ix])
  face.rotation.y=ix*PI/2.
  face.position=Vector3(0,data.dial_y,0)+face.basis.z*2.487
  for l in 2:
   var part:=MeshInstance3D.new();own(face,part,scene,["Hour","Minute"][l])
   part.mesh=hour if l==0 else minute;part.position.z=l*.07
 var bob:=MeshInstance3D.new();own(group,bob,scene,"Pendulum")
 bob.mesh=model(data.bob);bob.position.y=data.pendulum_y;bob.set_script(load(LIB+"pendulum.gd"))
 var packed:=PackedScene.new()
 if packed.pack(scene)!=OK or ResourceSaver.save(packed,PACK,ResourceSaver.FLAG_COMPRESS)!=OK:quit(1);return
 var rows:Array=JSON.parse_string(FileAccess.get_file_as_string(INDEX))
 var box:AABB=group.transform*craft.mesh.get_aabb()
 box=box.merge(group.transform*bob.transform*bob.mesh.get_aabb())
 for i in rows.size():
  if rows[i][0]==PACK:
   var pos:=box.get_center()
   rows[i]=[PACK,snappedf(pos.x,.01),snappedf(pos.y,.01),snappedf(pos.z,.01),snappedf(Vector2(box.size.x,box.size.z).length()*.5+.25,.01),snappedf(box.size.y*.5+.15,.01),42.]
 var file:=FileAccess.open(INDEX,FileAccess.WRITE)
 file.store_string(JSON.stringify(rows));file.close()
 print("CLOCK GALLERY ",box," / ",craft.mesh.get_surface_count()," static finishes plus four live dials and the bob")
 scene.free()
 quit()
