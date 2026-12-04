extends SceneTree
## Bake shared shop-quality furniture to native meshes; only occupied spatial cells stream.
const OUT := "res://assets/v42/commons/"
const Lod := preload("res://authoring/v40retail/mesh_lods.gd")
var mats := {}
var models := {}
func xyz(a:Array)->Vector3: return Vector3(a[0],a[1],a[2])
func json(path:String)->Variant: return JSON.parse_string(FileAccess.get_file_as_string(path))
func fail(msg:String)->void: push_error(msg);quit(1)
func _initialize()->void:call_deferred("run")
func material(kind:String, tex:Texture2D)->Material:
 var path:=OUT+kind+".tres"
 if kind=="enamel":
  var skin:=ShaderMaterial.new();skin.shader=load(OUT+"finishes.gdshader");skin.resource_name="V42_WorkshopFinishes"
  if ResourceSaver.save(skin,path)!=OK:return null
  return load(path)
 var m:=StandardMaterial3D.new()
 m.vertex_color_use_as_albedo=true;m.vertex_color_is_srgb=true
 m.resource_name="V42_"+kind
 m.roughness=.70
 if kind=="metal":m.metallic=.50;m.roughness=.38
 if kind=="lamp":m.emission_enabled=true;m.emission=Color("#ffe4bb");m.emission_energy_multiplier=1.4
 if kind=="print":m.albedo_texture=tex;m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC;m.roughness=.62
 if ResourceSaver.save(m,path)!=OK:return null
 return load(path)
func surface(mesh:ArrayMesh,dir:String,s:Array)->void:
 var f:=FileAccess.open(dir.path_join(s[1]),FileAccess.READ)
 var n:=f.get_32();var ni:=f.get_32();var raw:=f.get_buffer(n*36)
 var v:=PackedVector3Array();var normals:=PackedVector3Array();var colors:=PackedColorArray();var uv:=PackedVector2Array()
 var tags:=PackedVector2Array()
 var furniture:bool=s[0]=="enamel"
 if furniture:tags.resize(n)
 v.resize(n);normals.resize(n);colors.resize(n);uv.resize(n)
 for i in n:
  var k:=36*i
  v[i]=Vector3(raw.decode_float(k),raw.decode_float(k+4),raw.decode_float(k+8));normals[i]=Vector3(raw.decode_float(k+12),raw.decode_float(k+16),raw.decode_float(k+20))
  colors[i]=Color8(raw[k+32],raw[k+33],raw[k+34]);uv[i]=Vector2(raw.decode_float(k+24),raw.decode_float(k+28))
  if furniture:
   var rgb:int=(int(raw[k+32])<<16)+(int(raw[k+33])<<8)+int(raw[k+34])
   var tag:=0.
   if rgb in [0xac7852,0xd5ac78,0x583b32]:tag=1.
   elif rgb in [0x356c6b,0xa45d56,0x66739a,0x628675,0xb07b67,0x7e93a2]:tag=2.
   elif rgb in [0xeee3cc,0xc58b70,0xc6c9ac,0xead4ab,0xe5a447,0xb57154]:tag=3.
   tags[i]=Vector2(tag,0)
 var a:=[];a.resize(Mesh.ARRAY_MAX)
 if furniture:a[Mesh.ARRAY_TEX_UV2]=tags
 a[Mesh.ARRAY_VERTEX]=v;a[Mesh.ARRAY_NORMAL]=normals;a[Mesh.ARRAY_COLOR]=colors;a[Mesh.ARRAY_TEX_UV]=uv;a[Mesh.ARRAY_INDEX]=f.get_buffer(ni*4).to_int32_array()
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a);var i:=mesh.get_surface_count()-1
 mesh.surface_set_material(i,mats[s[0]]);mesh.surface_set_name(i,s[0])
func attach(root_node:Node,parent:Node,node:Node)->void:
 parent.add_child(node,true);node.owner=root_node
func run()->void:
 var dir:=OS.get_cmdline_user_args()[0];var input:Dictionary=json(dir.path_join("fabrication.json"))
 for name in ["forms","cells"]:DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+name))
 var image:=Image.load_from_file(dir.path_join("prints.png"));image.generate_mipmaps()
 var texpath:=OUT+"editions.res"
 if ResourceSaver.save(ImageTexture.create_from_image(image),texpath,ResourceSaver.FLAG_COMPRESS)!=OK:fail("Cannot bake editions");return
 for kind in ["enamel","metal","lamp","print"]:mats[kind]=material(kind,load(texpath))
 var seasons:=Image.load_from_file(dir.path_join("seasons.png"));seasons.generate_mipmaps()
 var seasonal_path:=OUT+"season-editions.res"
 if ResourceSaver.save(ImageTexture.create_from_image(seasons),seasonal_path,ResourceSaver.FLAG_COMPRESS)!=OK:fail("Cannot bake seasonal print");return
 var paper:=ShaderMaterial.new();paper.shader=load(OUT+"season.gdshader")
 paper.set_shader_parameter("sheet",load(seasonal_path))
 if ResourceSaver.save(paper,OUT+"calendar.tres")!=OK:fail("Cannot bake calendar");return
 mats["calendar"]=load(OUT+"calendar.tres")
 var lod_count:=0
 for k:String in input.kits:
  var mesh:=ArrayMesh.new();mesh.resource_name=k
  for s:Array in input.kits[k].surfaces:surface(mesh,dir,s)
  if Lod.append_for_distance(mesh):lod_count+=1
  var path:=OUT+"forms/"+k+".res"
  if ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)!=OK:fail("Cannot bake "+path);return
  models[k]=load(path)
 var moving_meshes:Dictionary={}
 for k:String in input.moving:
  var m:=ArrayMesh.new();m.resource_name=k
  for s:Array in input.moving[k].surfaces:surface(m,dir,s)
  var path:=OUT+"forms/"+k+".res"
  if ResourceSaver.save(m,path,ResourceSaver.FLAG_COMPRESS)!=OK:fail("Cannot save clockwork");return
  moving_meshes[k]=load(path)
 var index:Array=[]
 for key:String in input.cells:
  var cell:=Node3D.new();cell.name="Concourse_"+key;var bounds:=AABB();var first:=true
  for row:Array in input.cells[key]:
   var k:String=row[0];var anchor:=Node3D.new();anchor.name=row[5];anchor.position=Vector3(row[1],row[2]+.001,row[3]);anchor.rotation.y=row[4];attach(cell,cell,anchor)
   var geometry:=MeshInstance3D.new();geometry.name="Craft";geometry.mesh=models[k];attach(cell,anchor,geometry)
   if k.begins_with("clock_"):
    var movement:=Node3D.new();movement.name="Movement";movement.set_script(load(OUT+"movement.gd"))
    attach(cell,anchor,movement)
    # The only large clock workshop kit has a 2.54m plinth and a brass rim of 0.8001m.
    var r:=2.54*.315
    var centre:=Vector3(-6.4*.16,.90+1.18*r,-4.1*.14)
    var positions:={"Hour":Vector3(0,0,.087),"Minute":Vector3(0,0,.116),"gear_18":Vector3(-.26,-.18,0),"gear_13":Vector3(.1895,-.18,0),"gear_11":Vector3(.1895,.168,0)}
    for component:String in positions:
     var part:=MeshInstance3D.new();part.name=component;part.mesh=moving_meshes[component]
     var off:Vector3=positions[component]
     part.position=centre+Vector3(off.x*r,off.y*r,off.z);part.scale=Vector3.ONE*r
     attach(cell,movement,part)
   var bb:AABB=anchor.transform*geometry.get_aabb()
   bounds=bb if first else bounds.merge(bb);first=false
   if not input.kits[k].colliders.is_empty():
    var body:=StaticBody3D.new();body.name="Furniture";attach(cell,anchor,body)
    for b:Array in input.kits[k].colliders:
     var hit:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=Vector3(b[3],b[4],b[5]);hit.position=xyz(b);hit.shape=shape;attach(cell,body,hit)
  var pack:=PackedScene.new();var path:=OUT+"cells/"+key+".scn"
  if pack.pack(cell)!=OK or ResourceSaver.save(pack,path,ResourceSaver.FLAG_COMPRESS)!=OK:fail("Cannot bake "+path);return
  var c:=bounds.get_center()
  index.append([path,snappedf(c.x,.01),snappedf(c.y,.01),snappedf(c.z,.01),snappedf(Vector2(bounds.size.x,bounds.size.z).length()*.5+.25,.01),snappedf(bounds.size.y*.5+.15,.01),8.0])
  cell.free()
 var f:=FileAccess.open(OUT+"index.json",FileAccess.WRITE);f.store_string(JSON.stringify(index));f.close()
 print("COMMONS_BAKED cells=",index.size()," forms=",models.size()," models_with_lod=",lod_count)
 quit()
