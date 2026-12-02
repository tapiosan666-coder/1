extends SceneTree
## Dress the walking rig with the commuter face and articulated footwear,
## retaining all eight existing street outfits and their original skin bindings.
const OUT:="res://assets/v41/motion/street/"
func _initialize()->void:call_deferred("run")
func vertex_paint(title:String)->StandardMaterial3D:
 var mat:=StandardMaterial3D.new();mat.resource_name=title
 mat.vertex_color_use_as_albedo=true;mat.vertex_color_is_srgb=true;mat.roughness=.84
 return mat
func subset(src:Array,seq:PackedInt32Array,offset:Vector3,skin:bool)->Array:
 var vertices:=PackedVector3Array();var normals:=PackedVector3Array();var color:=PackedColorArray()
 var indices:=PackedInt32Array();var weights:=PackedFloat32Array();var binds:=PackedInt32Array();var mapping:Dictionary={}
 for j in seq:
  if not mapping.has(j):
   mapping[j]=vertices.size();vertices.append(src[Mesh.ARRAY_VERTEX][j]-offset);normals.append(src[Mesh.ARRAY_NORMAL][j])
   var ink:Color=src[Mesh.ARRAY_COLOR][j];ink.a=1.;color.append(ink)
   if skin:
    var b:Vector2=src[Mesh.ARRAY_TEX_UV][j];var mix_weight:float=src[Mesh.ARRAY_TEX_UV2][j].x
    binds.append_array(PackedInt32Array([roundi(b.x),roundi(b.y),0,0]));weights.append_array(PackedFloat32Array([1.-mix_weight,mix_weight,0.,0.]))
  indices.append(mapping[j])
 var a:=[];a.resize(Mesh.ARRAY_MAX)
 a[Mesh.ARRAY_VERTEX]=vertices;a[Mesh.ARRAY_NORMAL]=normals;a[Mesh.ARRAY_COLOR]=color;a[Mesh.ARRAY_INDEX]=indices
 if skin:a[Mesh.ARRAY_BONES]=binds;a[Mesh.ARRAY_WEIGHTS]=weights
 return a
func run()->void:
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
 var a:Array=load("res://assets/v41/motion/commuter.res").surface_get_arrays(0)
 var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX]
 var groups:Dictionary={}
 for key in ["skin","ink","eye_l","eye_r","shoe"]:groups[key]=PackedInt32Array()
 for i in range(0,ix.size(),3):
  var j:=ix[i];var bone:=roundi(a[Mesh.ARRAY_TEX_UV][j].x);var key:=""
  var part:=roundi(a[Mesh.ARRAY_TEX_UV2][j].y)
  if bone==9:
   if part==1:key="skin"
   elif part==0:key="ink"
   elif part>=3:key="eye_l" if a[Mesh.ARRAY_VERTEX][j].x<0. else "eye_r"
  elif bone>=10:key="shoe"
  if key!="":groups[key].append_array(ix.slice(i,i+3))
 var face:=ArrayMesh.new();var skin:=StandardMaterial3D.new()
 skin.resource_name="Skin";skin.albedo_color=Color("d4a98e");skin.roughness=.76
 var ink:=vertex_paint("Face ink");var eyes:=vertex_paint("Iris and eye membrane")
 for key in ["skin","ink"]:
  face.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,subset(a,groups[key],Vector3(0,1.7,0),false))
  face.surface_set_material(face.get_surface_count()-1,skin if key=="skin" else ink)
 assert(ResourceSaver.save(face,OUT+"face.res",ResourceSaver.FLAG_COMPRESS)==OK)
 for side in ["eye_l","eye_r"]:
  var mesh:=ArrayMesh.new()
  mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,subset(a,groups[side],Vector3(-.041 if side=="eye_l" else .041,1.691,-.092),false))
  mesh.surface_set_material(0,eyes);assert(ResourceSaver.save(mesh,OUT+side+".res",ResourceSaver.FLAG_COMPRESS)==OK)
 var shoe:=subset(a,groups.shoe,Vector3.ZERO,true)
 var suede:=vertex_paint("Canvas, laces and rubber")
 for cut in ["rugby","field","blazer","bomber"]:
  for variant in 2:
   var base:String=cut+str(variant)+".res";var m=load("res://assets/v39/people/"+base)
   var fabric:Array=m.surface_get_arrays(0);var old:PackedInt32Array=fabric[Mesh.ARRAY_INDEX]
   var retained:=PackedInt32Array()
   for i in range(0,old.size(),3):
    var upper:=false
    for k in 3:upper=upper or fabric[Mesh.ARRAY_VERTEX][old[i+k]].y>.1505
    if upper:retained.append_array(old.slice(i,i+3))
   fabric[Mesh.ARRAY_INDEX]=retained
   var finished:=ArrayMesh.new()
   finished.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,fabric);finished.surface_set_material(0,m.surface_get_material(0))
   finished.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,shoe);finished.surface_set_material(1,suede)
   assert(ResourceSaver.save(finished,OUT+base,ResourceSaver.FLAG_COMPRESS)==OK)
 quit()
