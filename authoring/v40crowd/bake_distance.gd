extends SceneTree
## Store the original four animation clips on the original medium-distance silhouette.
## CPU uploads a few IDs and transforms. At distance the renderer samples vertices directly.
const OUT:="res://assets/gameplay/v40/"
func _initialize()->void:
 var source:ArrayMesh=load("res://assets/gameplay/pedestrian.res")
 var original:ArrayMesh=load("res://assets/gameplay/pedestrian-far.res")
 var a:Array=source.surface_get_arrays(0)
 var mid_indices:PackedInt32Array=original.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
 var far_indices:=PackedInt32Array()
 var lods:Array=RenderingServer.mesh_get_surface(source.get_rid(),0).lods
 for lod:Dictionary in lods:
  var bytes:PackedByteArray=lod.index_data;var tris:=bytes.size()/6
  if tris>=175 and tris<=350:
   far_indices.resize(tris*3)
   for i in far_indices.size():far_indices[i]=bytes.decode_u16(i*2)
   break
 assert(not far_indices.is_empty())
 # The native coarse decimator loses uppers and retains just a few sole triangles.
 # Both shoes are separate pieces. Keep v39's paired soles and uppers on all distances.
 var repaired:=PackedInt32Array()
 for choice in 2:
  var sequence:PackedInt32Array=far_indices if choice==0 else mid_indices
  for first in range(0,sequence.size(),3):
   var is_shoe:=true
   for corner in 3:
    var index:int=sequence[first+corner]
    if a[Mesh.ARRAY_VERTEX][index].y>.17 or a[Mesh.ARRAY_COLOR][index].a>.01:
     is_shoe=false;break
   if is_shoe==(choice==1):
    for corner in 3:repaired.append(sequence[first+corner])
 far_indices=repaired
 var atlas_slots:Dictionary={}
 for indices:PackedInt32Array in [mid_indices,far_indices]:
  for j:int in indices:
   if not atlas_slots.has(j):atlas_slots[j]=atlas_slots.size()
 var raw:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/gameplay/gait.json"))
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
 assert(ResourceSaver.save(atlas,OUT+"distance-poses.res",ResourceSaver.FLAG_COMPRESS)==OK)
 if not "--poses-only" in OS.get_cmdline_user_args():
  compact_mesh(a,atlas_slots,mid_indices,"mid")
  compact_mesh(a,atlas_slots,far_indices,"far")
 print("distance pose atlas ",atlas.get_size());quit()
func compact_mesh(original:Array,slots:Dictionary,indices:PackedInt32Array,name:String)->void:
 var v:=PackedVector3Array();var n:=PackedVector3Array();var uv:=PackedVector2Array();var aux:=PackedVector2Array();var c:=PackedColorArray()
 var faces:=PackedInt32Array();var mapping:Dictionary={}
 for j:int in indices:
  if not mapping.has(j):
   mapping[j]=v.size();v.append(original[Mesh.ARRAY_VERTEX][j]);n.append(original[Mesh.ARRAY_NORMAL][j]);c.append(original[Mesh.ARRAY_COLOR][j])
   uv.append(Vector2(slots[j],1. if roundi(original[Mesh.ARRAY_TEX_UV][j].x)==9 else 0.));aux.append(original[Mesh.ARRAY_TEX_UV2][j])
  faces.append(mapping[j])
 var a:Array=[];a.resize(Mesh.ARRAY_MAX);a[Mesh.ARRAY_VERTEX]=v;a[Mesh.ARRAY_NORMAL]=n;a[Mesh.ARRAY_COLOR]=c;a[Mesh.ARRAY_TEX_UV]=uv;a[Mesh.ARRAY_TEX_UV2]=aux;a[Mesh.ARRAY_INDEX]=faces
 var m:=ArrayMesh.new();m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
 assert(ResourceSaver.save(m,OUT+name+".res",ResourceSaver.FLAG_COMPRESS)==OK)
 print(name," ",v.size()," vertices ",indices.size()/3," triangles")
