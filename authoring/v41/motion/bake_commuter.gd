extends SceneTree
## Usage: godot --headless -s res://authoring/v41/motion/bake_commuter.gd -- /tmp/output
## Python, NumPy and SciPy are authoring dependencies only. Runtime loads the baked Godot meshes directly.
func _initialize()->void:call_deferred("bake")
func bake()->void:
 var dir:=OS.get_cmdline_user_args()[0]
 DirAccess.make_dir_recursive_absolute(dir)
 var old:=load("res://assets/gameplay/pedestrian.res") as ArrayMesh
 var ar:=old.surface_get_arrays(0)
 var f:=FileAccess.open(dir+"/source.bin",FileAccess.WRITE)
 for field in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_INDEX]:
  var bytes:PackedByteArray=ar[field].to_byte_array();f.store_32(bytes.size());f.store_buffer(bytes)
 f.close()
 var out: Array=[]
 var status:=OS.execute("python",PackedStringArray([ProjectSettings.globalize_path("res://authoring/v41/motion/commuter.py"),dir]),out,true)
 print(out)
 if status!=0:quit(status);return
 f=FileAccess.open(dir+"/art.bin",FileAccess.READ)
 var a:=[];a.resize(Mesh.ARRAY_MAX)
 a[Mesh.ARRAY_VERTEX]=f.get_buffer(f.get_32()).to_vector3_array()
 a[Mesh.ARRAY_NORMAL]=f.get_buffer(f.get_32()).to_vector3_array()
 a[Mesh.ARRAY_COLOR]=f.get_buffer(f.get_32()).to_color_array()
 a[Mesh.ARRAY_TEX_UV]=f.get_buffer(f.get_32()).to_vector2_array()
 a[Mesh.ARRAY_TEX_UV2]=f.get_buffer(f.get_32()).to_vector2_array()
 a[Mesh.ARRAY_INDEX]=f.get_buffer(f.get_32()).to_int32_array()
 f.close()
 var staging:=ImporterMesh.new();staging.add_surface(Mesh.PRIMITIVE_TRIANGLES,a);staging.generate_lods(35.,65.,[])
 var dest:="res://assets/v41/motion/"
 var mesh:=staging.get_mesh()
 assert(ResourceSaver.save(mesh,dest+"commuter.res",ResourceSaver.FLAG_COMPRESS)==OK)
 var mid:=PackedInt32Array();var far:=PackedInt32Array()
 for level in staging.get_surface_lod_count(0):
  var idx:=staging.get_surface_lod_indices(0,level);var tris:=idx.size()/3
  if mid.is_empty() and tris<=1200:mid=idx
  if far.is_empty() and tris<=420:far=idx
 assert(not mid.is_empty() and not far.is_empty())
 # Small disconnected shoe and face surfaces get culled by the coarse geometric decimator.
 # Retain their medium topology; the other silhouette surfaces use the coarsest bank.
 var silhouette:=PackedInt32Array()
 for band in 2:
  var src:PackedInt32Array=far if band==0 else mid
  for corner in range(0,src.size(),3):
   var important:=true
   for vtx in 3:
    var j:int=src[corner+vtx];var y:float=a[Mesh.ARRAY_VERTEX][j].y
    if y>=.168 and y<1.48:important=false
   if important==(band==1):
    for vtx in 3:silhouette.append(src[corner+vtx])
 far=silhouette
 var atlas_slots:Dictionary={}
 for idx:PackedInt32Array in [mid,far]:
  for j in idx:
   if not atlas_slots.has(j):atlas_slots[j]=atlas_slots.size()
 var raw:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(dest+"gait.json"))
 var palette:=Image.create_from_data(raw.width,raw.height,false,Image.FORMAT_RGBAH,Marshalls.base64_to_raw(raw.rgba_half))
 var atlas:=Image.create(atlas_slots.size(),raw.height*3,false,Image.FORMAT_RGBAH)
 for frame in raw.height:
  var matrices:Array[Transform3D]=[]
  for j in int(raw.width)/3:
   var x:=palette.get_pixel(j*3,frame);var y:=palette.get_pixel(j*3+1,frame);var z:=palette.get_pixel(j*3+2,frame)
   matrices.append(Transform3D(Basis(Vector3(x.r,y.r,z.r),Vector3(x.g,y.g,z.g),Vector3(x.b,y.b,z.b)),Vector3(x.a,y.a,z.a)))
  for j:int in atlas_slots:
   var uv:Vector2=a[Mesh.ARRAY_TEX_UV][j];var weight:float=a[Mesh.ARRAY_TEX_UV2][j].x;var idx:int=atlas_slots[j]
   var t1:=matrices[roundi(uv.x)];var t2:=matrices[roundi(uv.y)]
   var v:Vector3=a[Mesh.ARRAY_VERTEX][j];var n:Vector3=a[Mesh.ARRAY_NORMAL][j]
   var p:Vector3=(t1*v).lerp(t2*v,weight);var norm:Vector3=(t1.basis*n).lerp(t2.basis*n,weight)
   atlas.set_pixel(idx,3*frame,Color(p.x,p.y,p.z,0.));atlas.set_pixel(idx,3*frame+1,Color(norm.x,norm.y,norm.z,0.))
   var dx:=t1.basis.x.lerp(t2.basis.x,weight)
   atlas.set_pixel(idx,3*frame+2,Color(dx.x,dx.y,dx.z,0.))
 assert(ResourceSaver.save(atlas,dest+"poses.res",ResourceSaver.FLAG_COMPRESS)==OK)
 # Bake compact LODs using the same layout as the distance shader.
 for lod in ["mid","far"]:
  var indices:PackedInt32Array=mid if lod=="mid" else far
  var v:=PackedVector3Array();var n:=PackedVector3Array();var uv:=PackedVector2Array();var aux:=PackedVector2Array();var c:=PackedColorArray()
  var faces:=PackedInt32Array();var mapping:Dictionary={}
  for j in indices:
   if not mapping.has(j):
    mapping[j]=v.size();v.append(a[Mesh.ARRAY_VERTEX][j]);n.append(a[Mesh.ARRAY_NORMAL][j]);c.append(a[Mesh.ARRAY_COLOR][j])
    uv.append(Vector2(atlas_slots[j],1. if roundi(a[Mesh.ARRAY_TEX_UV][j].x)==9 else 0.));aux.append(a[Mesh.ARRAY_TEX_UV2][j])
   faces.append(mapping[j])
  var arrays:=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=v;arrays[Mesh.ARRAY_NORMAL]=n;arrays[Mesh.ARRAY_COLOR]=c;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_TEX_UV2]=aux;arrays[Mesh.ARRAY_INDEX]=faces
  var m:=ArrayMesh.new();m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
  assert(ResourceSaver.save(m,dest+lod+".res",ResourceSaver.FLAG_COMPRESS)==OK)
  print(lod," ",v.size()," vertices ",faces.size()/3," triangles")
 quit()
