extends SceneTree
## Offline clipping of the visible shell and its native collision from the same prisms.
## This operates on the v40 selected streaming cell, preserving its existing materials and UVs.
const OUT := "res://assets/v40/stream/es_cells"
var masks: Array[Dictionary] = []
var edited := 0
var replacements: Dictionary = {}
var totals := {"triangles_split":0, "surfaces":0,"colliders":0,"instances":0}
func read_json(path:String):
 return JSON.parse_string(FileAccess.get_file_as_string(path))

func _initialize() -> void:
 call_deferred("bake")

func prism(center:Vector3, u:Vector3, s0:float,s1:float,width:float,y0:float,y1:float, extra:Array=[]) -> void:
 var n:=Vector3(-u.z,0,u.x)
 var bounds:=AABB(center+u*s0-n*width+Vector3.UP*y0,Vector3.ZERO)
 for s:float in [s0,s1]:
  for side:float in [-width,width]:
   for h:float in [y0,y1]:
    bounds=bounds.expand(center+u*s+side*n+Vector3.UP*h)
 var planes:Array[Plane]=[]
 for entry in [[u,s1],[-u,-s0],[n,width],[-n,width],[Vector3.UP,y1],[Vector3.DOWN,-y0]]:
  var axis:Vector3=entry[0]
  planes.append(Plane(axis,center.dot(axis)+float(entry[1])))
 for p:Plane in extra:planes.append(p)
 masks.append({"bounds":bounds.grow(.0005),"planes":planes})

func flight_masks(m:Dictionary,new:bool,cut:Dictionary):
 var c:=Vector3(m.c[0],m.low_y,m.c[2])
 var u:=Vector3(m.u[0],0,m.u[1]).normalized()
 var h:=float(m.run_m)*.5
 var r:=float(m.rise_m)
 if new:
  # Through slab, soffit and light baffles at the new upper entry. No change to
  # the upper floor beyond the top comb or to the lower floor beneath the flight.
  prism(c,u,cut.start,h+float(cut.end_extra),cut.side,r-1.05,r+.16)
  # The two gallery-end stations meet the existing outdoor/atrium parapet.
  # Cut a real doorway through that former rail at the supported landing only.
  if str(m.id).begins_with("E3-23-"):
   prism(c,u,-h-4.10,-h+.22,.92,.032,2.35)
  if str(m.id).begins_with("CE12-"):
   prism(c,u,h-.85,h+2.6,.92,r+.028,r+2.35)
  return
 # Retire the actual inclined truss/edge assembly. The y constraints preserve
 # the adjacent stores and the circulation slab at each terminal.
 var slope:=r/(h*2.)
 var axis:=Vector3.UP-u*slope
 var max_ramp:=Plane(axis.normalized(),(axis.dot(c)+r*.5+1.38)/axis.length())
 var min_ramp:=Plane(-axis.normalized(),(-axis.dot(c)-r*.5+1.05)/axis.length())
 prism(c,u,-h-1.58,h+1.58,1.32,.034,r-.07,[max_ramp,min_ramp])
 # The retired comb plates share the level's top plane with tiled decking.
 # Only the original brush-metal face is cut here; structural floor at identical
 # height and landing plates belonging to installed banks stay.
 for end:float in [-1.,1.]:
  var terminal_y:=r if end>0.0 else 0.0
  prism(c,u,end*(h+.77)-1.05,end*(h+.77)+1.05,1.28,terminal_y-.08,terminal_y+.14)
  masks.back()["only_material"]="m39.res"
  # An additional, separately batched projected marking sits exactly 1 mm over
  # the floor (v30 m99, 1.44 x 0.30 m). It belongs to the retired threshold.
  prism(c,u,end*(h+1.65)-.23,end*(h+1.65)+.23,.78,terminal_y-.006,terminal_y+.008)
  masks.back()["only_material"]="m99.res"
 # Upper shaft perimeter including the accessible flared end on the original plan.
 prism(c,u,-h-1.58,h+1.58,1.48,r+.035,r+1.34)
 # Original below-floor truss noses can project into the repaired shaft.
 prism(c,u,-h-1.58,h+1.58,1.24,-.32,-.075,[max_ramp,min_ramp])

func nearby(b:AABB, choices:Array)->Array:
 var selected:Array=[]
 for m:Dictionary in choices:
  if b.intersects(m.bounds):selected.append(m)
 return selected

func bake()->void:
 # The dummy RenderingServer returns identity transforms and empty batch data.
 # A dummy bake silently leaves the old glass and escalator case in the mall.
 if RenderingServer.get_video_adapter_name().strip_edges() in ["","Dummy"]:
  push_error("Bake under a Vulkan/GL display (Linux: X11 + Mesa llvmpipe also works). A real MultiMesh buffer is required.")
  quit(3)
  return
 RenderingServer.set_render_loop_enabled(false)
 var design:Dictionary=read_json("res://source/v40_stream/movement_es.json")
 for row:Dictionary in design.moves:
  flight_masks(row.before,false,design.cut)
  flight_masks(row.after,true,design.cut)
 # Merged twin-machine skins span across the central spine. Remove their
 # real contours at the retired lower and upper floors, retaining flat finishes.
 for row:Dictionary in design.moves:
  if not str(row.id).ends_with("-UP"):continue
  var e:Dictionary=row.before
  for other:Dictionary in design.moves:
   if other.id!=str(row.id).trim_suffix("-UP")+"-DOWN":continue
   var mate:Dictionary=other.before
   var c:=Vector3((e.c[0]+mate.c[0])*.5,e.low_y,(e.c[2]+mate.c[2])*.5)
   var u:=Vector3(e.u[0],0,e.u[1]).normalized()
   var w:=Vector2(e.c[0]-mate.c[0],e.c[2]-mate.c[2]).length()*.5+1.83
   var half:=float(e.run_m)*.5
   prism(c,u,-half-2.15,half+2.15,w,-.035,e.rise_m+1.85)
   masks.back()["preserve_levels"]=[float(e.low_y),float(e.high_y)]
 var old_slots:="res://source/v40_stream/retired_es_slots.json"
 if FileAccess.file_exists(old_slots):
  for slot:Dictionary in read_json(old_slots):
   prism(Vector3(slot.c[0],slot.y,slot.c[1]), Vector3(slot.u[0],0,slot.u[1]),-float(slot.half_length)-.18,float(slot.half_length)+.18,float(slot.half_width)+.28,.04,1.32)
   for end:float in [-1.,1.]:
    var mark_c:=end*(float(slot.half_length)+.10)
    prism(Vector3(slot.c[0],slot.y,slot.c[1]),Vector3(slot.u[0],0,slot.u[1]),mark_c-.23,mark_c+.23,.78,-.006,.008)
    masks.back()["only_material"]="m99.res"
  # The three never-built roof pairs had one shared transverse railing
  # extending BETWEEN the two slots. Remove both end caps across that seam.
  var historic:Array=read_json(old_slots)
  for slot:Dictionary in historic:
   if not (str(slot.id).ends_with("UP-3F-RF") or str(slot.id).ends_with("UP-B1-1F")):continue
   var mate_id:=str(slot.id).replace("-UP-","-DOWN-")
   for mate:Dictionary in historic:
    if mate.id!=mate_id:continue
    var c:=Vector3((slot.c[0]+mate.c[0])*.5,slot.y,(slot.c[1]+mate.c[1])*.5)
    var u:=Vector3(slot.u[0],0,slot.u[1]).normalized()
    var w:=float(slot.half_width)+Vector2(slot.c[0]-mate.c[0],slot.c[1]-mate.c[1]).length()*.5+.15
    prism(c,u,-float(slot.half_length)-.9,float(slot.half_length)+.9,w+.42,-.04,1.94)
    masks.back()["preserve_levels"]=[c.y]
    masks.back()["old_info_board"]=true
    for end:float in [-1.,1.]:
     prism(c,u,end*float(slot.half_length)-.85,end*float(slot.half_length)+.85,w,-.04,1.38)
     masks.back()["min_face_top"]=c.y+.002
 var override_paths:Dictionary=read_json("res://assets/v40/stream/world-overrides.json")
 var clean:Dictionary=read_json("res://source/v40_stream/clean.json").rows
 var prep:Dictionary={}
 for row:Dictionary in read_json("res://source/v33/prepared-world.json").rows:
  prep[row.id]=row.path
 var zones:Array=read_json("res://assets/v30/world/index.json").zones
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
 for z:Dictionary in zones:
  if not z.tier in ["shell","physics","interior","detail"]:continue
  # v30 replicated each large collision face into EVERY intersected tile,
  # including distant cells. Inspect actual physics geometry in all cells.
  var relevant:Array=masks if z.tier=="physics" else nearby(AABB(Vector3(z.x*48,-10,z.z*48),Vector3(48,35,48)).grow(.002),masks)
  if z.tier in ["interior","detail"]:
   # The v12 free-standing "unbuilt escalator" signs were baked into the
   # furniture tier, independently of the glazed enclosure in the shell.
   relevant=relevant.filter(func(m): return m.get("old_info_board",false))
  if relevant.is_empty():continue
  var path:String=override_paths.get(z.id,prep.get(z.id,z.path))
  if clean.has(z.id):
   var proof:Array=clean[z.id]
   if path==z.path or path==proof[0]:
    path=proof[1] if not str(proof[1]).is_empty() else proof[0]
  var scene:=load(path) as PackedScene
  if scene==null:push_error(path);quit(3);return
  var root=scene.instantiate()
  edited=0
  for child in root.get_children():
   if child is MeshInstance3D and child.mesh!=null:
    var mask_list:=nearby((child.transform*child.mesh.get_aabb()).grow(.003),relevant)
    if not mask_list.is_empty():
     var replacement=trim_mesh(child.mesh,child.transform,mask_list)
     if replacement!=child.mesh:
      if replacement==null:child.free()
      else:child.mesh=replacement
   elif child is MultiMeshInstance3D:trim_multimesh(root,child,relevant)
   elif child is Label3D and z.tier=="detail":
    for m:Dictionary in relevant:
     if m.get("old_info_board",false) and m.bounds.has_point(child.position):
      child.free();edited+=1;break
   elif child is StaticBody3D:
    for col in child.get_children():
     if col is CollisionShape3D and not col.disabled and col.shape!=null:trim_shape(child,col,relevant)
    if child.get_child_count()==0:child.free()
   elif child is OccluderInstance3D and child.occluder!=null:
    # A room-level roof occluder would still cover the newly cut opening if the
    # whole occluder is preserved. Clip its actual triangle silhouette as well.
    var occ=child.occluder
    if occ is ArrayOccluder3D:
     var arr:Array=[];arr.resize(Mesh.ARRAY_MAX)
     arr[Mesh.ARRAY_VERTEX]=occ.vertices;arr[Mesh.ARRAY_INDEX]=occ.indices
     var trimmed=trim_arrays(arr,child.transform,relevant)
     if trimmed!=null:
      if trimmed[Mesh.ARRAY_INDEX].is_empty():child.free()
      else:
       var o:=ArrayOccluder3D.new();o.set_arrays(trimmed[Mesh.ARRAY_VERTEX],trimmed[Mesh.ARRAY_INDEX]);child.occluder=o
  if edited>0:
   var dst:=OUT+"/"+str(z.id)+".scn"
   var packed:=PackedScene.new()
   if packed.pack(root)!=OK or ResourceSaver.save(packed,dst,ResourceSaver.FLAG_COMPRESS)!=OK:push_error(dst);quit(3);return
   replacements[z.id]=dst
   print("ES_SPACE ",z.id," ",edited," ",path)
  root.free()
 var file:=FileAccess.open(OUT+"/index.json",FileAccess.WRITE)
 file.store_string(JSON.stringify(replacements,"\t"));file.close()
 print("ES_SPACE_DONE ",totals," cells ",replacements.size())
 quit()

func trim_shape(body:StaticBody3D,col:CollisionShape3D,relevant:Array):
 var xf:=body.transform*col.transform
 var source=col.shape;var box:AABB
 if source is ConcavePolygonShape3D:box=xf*source.get_debug_mesh().get_aabb()
 elif source is BoxShape3D:box=xf*AABB(-source.size*.5,source.size)
 else:return
 var selected:=nearby(box.grow(.003),relevant)
 if selected.is_empty():return
 var faces:PackedVector3Array
 if source is ConcavePolygonShape3D:faces=source.get_faces()
 else:
  var cube:=BoxMesh.new();cube.size=source.size;faces=cube.get_faces()
 var arr:Array=[];arr.resize(Mesh.ARRAY_MAX);arr[Mesh.ARRAY_VERTEX]=faces
 var trimmed=trim_arrays(arr,xf,selected)
 if trimmed==null:return
 totals.colliders+=1
 var indices:PackedInt32Array=trimmed[Mesh.ARRAY_INDEX]
 if indices.is_empty():col.free();return
 var points:PackedVector3Array=trimmed[Mesh.ARRAY_VERTEX]
 var dest:=PackedVector3Array();dest.resize(indices.size())
 for i:int in indices.size():dest[i]=points[indices[i]]
 var shape:=ConcavePolygonShape3D.new()
 shape.backface_collision=source.backface_collision if source is ConcavePolygonShape3D else true
 shape.set_faces(dest);col.shape=shape

func trim_mesh(source:Mesh,xf:Transform3D,relevant:Array):
 var surfaces:Array=[];var changed:=false
 for i:int in source.get_surface_count():
  var arr:=source.surface_get_arrays(i)
  var material:=source.surface_get_material(i)
  var kind:=material.resource_path.get_file() if material!=null else ""
  var trimmed=trim_arrays(arr,xf,relevant,kind)
  if trimmed!=null:changed=true;totals.surfaces+=1
  surfaces.append(trimmed)
 if not changed:return source
 var result:=ArrayMesh.new()
 for i:int in surfaces.size():
  var a=surfaces[i] if surfaces[i]!=null else source.surface_get_arrays(i)
  if a[Mesh.ARRAY_INDEX]!=null and a[Mesh.ARRAY_INDEX].is_empty():continue
  result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
  result.surface_set_material(result.get_surface_count()-1,source.surface_get_material(i))
 return result if result.get_surface_count()>0 else null

func trim_multimesh(root:Node,n:MultiMeshInstance3D,relevant:Array):
 var m:=n.multimesh
 if m==null or m.mesh==null:return
 var unchanged:Array[int]=[]
 var split:=false
 for i:int in m.instance_count:
  var tr:=n.transform*m.get_instance_transform(i)
  var candidates:=nearby((tr*m.mesh.get_aabb()).grow(.003),relevant)
  if candidates.is_empty():unchanged.append(i);continue
  var mesh:Mesh=m.mesh
  var bounds:AABB=tr*m.mesh.get_aabb()
  var equipment:=false
  for mask:Dictionary in candidates:
   if not mask.has("preserve_levels"):continue
   var fits:=true
   # Rotated source-mesh AABBs are larger than the authored shape. Test vertices
   # in the world-space mask, since these resources also occur at active units.
   for j:int in mesh.get_surface_count():
    var material:=mesh.surface_get_material(j)
    var src:=material.resource_path.get_file() if material!=null else ""
    if src not in ["m2.res","m5.res","m39.res","m57.res","m58.res","m9.res"] and not mask.get("old_info_board",false):
     fits=false;break
    var verts:PackedVector3Array=mesh.surface_get_arrays(j)[Mesh.ARRAY_VERTEX]
    for v:Vector3 in verts:
     var wp:=tr*v
     for pl:Plane in mask.planes:
      if pl.distance_to(wp)>.012:fits=false;break
     if not fits:break
    if not fits:break
   if fits:equipment=true;break
  if equipment:
   mesh=null;edited+=1
  else:mesh=trim_mesh(m.mesh,tr,candidates)
  if mesh==m.mesh:unchanged.append(i);continue
  split=true;totals.instances+=1
  if mesh!=null:
   var piece:=MeshInstance3D.new()
   piece.mesh=mesh;piece.material_override=n.material_override;piece.transform=tr
   piece.cast_shadow=n.cast_shadow;piece.layers=n.layers
   piece.visibility_range_end=n.visibility_range_end;piece.visibility_range_end_margin=n.visibility_range_end_margin
   piece.gi_mode=n.gi_mode;piece.visibility_range_begin=n.visibility_range_begin;piece.visibility_range_begin_margin=n.visibility_range_begin_margin
   piece.visibility_range_fade_mode=n.visibility_range_fade_mode;piece.extra_cull_margin=n.extra_cull_margin
   if m.use_colors or m.use_custom_data:
    var batch:=MultiMesh.new();batch.transform_format=m.transform_format;batch.use_colors=m.use_colors;batch.use_custom_data=m.use_custom_data
    batch.mesh=mesh;batch.instance_count=1;batch.set_instance_transform(0,Transform3D.IDENTITY)
    if m.use_colors:batch.set_instance_color(0,m.get_instance_color(i))
    if m.use_custom_data:batch.set_instance_custom_data(0,m.get_instance_custom_data(i))
    var inst:=n.duplicate() as MultiMeshInstance3D
    inst.multimesh=batch;inst.transform=tr;root.add_child(inst);inst.owner=root;piece.free()
   else:root.add_child(piece);piece.owner=root
 if not split:return
 if unchanged.is_empty():n.free();return
 var fresh:=MultiMesh.new();fresh.transform_format=m.transform_format
 fresh.use_colors=m.use_colors;fresh.use_custom_data=m.use_custom_data;fresh.mesh=m.mesh;fresh.instance_count=unchanged.size()
 for j:int in unchanged.size():
  var i:=unchanged[j]
  fresh.set_instance_transform(j,m.get_instance_transform(i))
  if m.use_colors:fresh.set_instance_color(j,m.get_instance_color(i))
  if m.use_custom_data:fresh.set_instance_custom_data(j,m.get_instance_custom_data(i))
 n.multimesh=fresh

# Polygons carry barycentric weights on their parent face so interpolated normals,
# texcoords, tangent handedness and vertex colours survive the bake.
func subtract_face(poly:PackedVector3Array,tri:PackedVector3Array,planes:Array):
 var inside:=poly;var outside:Array=[]
 for plane:Plane in planes:
  var keep:=PackedVector3Array();var reject:=PackedVector3Array()
  var positive:=0;var negative:=0
  for i:int in inside.size():
   var a:=inside[i];var b:=inside[(i+1)%inside.size()]
   var da:=plane.distance_to(tri[0]*a.x+tri[1]*a.y+tri[2]*a.z)
   var db:=plane.distance_to(tri[0]*b.x+tri[1]*b.y+tri[2]*b.z)
   if da>.00002:reject.append(a);positive+=1
   elif da<-.00002:keep.append(a);negative+=1
   else:keep.append(a);reject.append(a)
   if (da>.00002 and db<-.00002) or (da<-.00002 and db>.00002):
    var p:=a.lerp(b,da/(da-db));keep.append(p);reject.append(p)
  if positive>0 and negative==0:return null
  if positive>0 and reject.size()>=3:outside.append(reject)
  inside=keep
  if inside.size()<3:return null
 return outside

func new_vertex(a:Array,index:Vector3i,w:Vector3)->int:
 if w.x>.999999:return index.x
 if w.y>.999999:return index.y
 if w.z>.999999:return index.z
 var dst:int=a[Mesh.ARRAY_VERTEX].size()
 for k:int in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR]:
  if a[k]==null:continue
  var value=a[k][index.x]*w.x+a[k][index.y]*w.y+a[k][index.z]*w.z
  a[k].append(value.normalized() if k==Mesh.ARRAY_NORMAL else value)
 if a[Mesh.ARRAY_TANGENT]!=null:
  var ta:PackedFloat32Array=a[Mesh.ARRAY_TANGENT]
  for i:int in 4:ta.append(ta[index.x*4+i]*w.x+ta[index.y*4+i]*w.y+ta[index.z*4+i]*w.z if i<3 else ta[index.x*4+3])
  a[Mesh.ARRAY_TANGENT]=ta
 return dst

func trim_arrays(arr:Array,xf:Transform3D,relevant:Array,material_name:String=""):
 var points:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
 var ids:PackedInt32Array=arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
 var count:int=ids.size() if not ids.is_empty() else points.size()
 var output:=PackedInt32Array()
 var work:Array=arr.duplicate();var changed:=false
 for k:int in range(0,count-2,3):
  var index:=Vector3i(k,k+1,k+2) if ids.is_empty() else Vector3i(ids[k],ids[k+1],ids[k+2])
  var a:=xf*points[index.x];var b:=xf*points[index.y];var c:=xf*points[index.z]
  var bounds:=AABB(a,Vector3.ZERO).expand(b).expand(c).grow(.0002)
  var selections:=nearby(bounds,relevant)
  if selections.is_empty():
   output.append(index.x);output.append(index.y);output.append(index.z);continue
  var tri:=PackedVector3Array([a,b,c])
  var polys:Array=[PackedVector3Array([Vector3.RIGHT,Vector3.UP,Vector3.BACK])]
  var hit:=false
  for m:Dictionary in selections:
   if m.has("only_material") and m.only_material!=material_name:continue
   # The glazing shoe (m57) has a horizontal underside at the original floor
   # height. It is still part of the retired casing even when exactly coplanar
   # with a new public slab. Other actual slab/finish faces remain protected.
   if m.has("preserve_levels") and material_name!="m57.res":
    var top:=maxf(a.y,maxf(b.y,c.y))
    var bottom:=minf(a.y,minf(b.y,c.y))
    var is_floor:=false
    # Coplanar slab/tile surfaces stay. The old flat comb/step plate is
    # retired separately by whole-instance identity (it lies on that plane).
    if top-bottom<.004:
     for h:float in m.preserve_levels:
      if absf(top-h)<.055:is_floor=true
    if is_floor:continue
   if m.has("min_face_top") and maxf(a.y,maxf(b.y,c.y))<m.min_face_top:continue
   var next:Array=[]
   for poly:PackedVector3Array in polys:
    var remaining=subtract_face(poly,tri,m.planes)
    if remaining==null:next.append(poly)
    else:next.append_array(remaining);hit=true
   polys=next
   if polys.is_empty():break
  if not hit:
   output.append(index.x);output.append(index.y);output.append(index.z);continue
  changed=true;totals.triangles_split+=1
  for poly:PackedVector3Array in polys:
   var base:=new_vertex(work,index,poly[0])
   for i:int in range(1,poly.size()-1):
    var b1:=new_vertex(work,index,poly[i]);var c1:=new_vertex(work,index,poly[i+1])
    var verts:PackedVector3Array=work[Mesh.ARRAY_VERTEX]
    if (verts[b1]-verts[base]).cross(verts[c1]-verts[base]).length_squared()<.00000000001:continue
    output.append(base);output.append(b1);output.append(c1)
 if not changed:return null
 work[Mesh.ARRAY_INDEX]=output;edited+=1
 return work
