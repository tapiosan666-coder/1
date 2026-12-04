extends SceneTree
## Rebuild only the mesh, occluder or collision resources touched by a gallery return.
## Inherited cell scenes preserve unrelated fixtures, hierarchy, materials and triggers.
const DEST := "res://assets/v44/resort/edges/"
const PROFILES := "res://authoring/v44/resort/bays.json"
const LOD := preload("res://authoring/v40retail/mesh_lods.gd")
var bays:Array=[]
const RETURNS := "res://authoring/v44/resort/returns.json"
var serial:int=0
var index:Dictionary={}
var details:Dictionary={}
var stage:String

func _initialize(): call_deferred("run")
func read_json(p:String): return JSON.parse_string(FileAccess.get_file_as_string(p))
func bounds_of(points:PackedVector3Array)->AABB:
 var b:=AABB(points[0],Vector3.ZERO)
 for p in points:b=b.expand(p)
 return b
func setup_bays():
 for rec:Dictionary in read_json(PROFILES):
  var n:=Vector3(rec.normal[0],0,rec.normal[1]);var t:=Vector3(n.z,0,-n.x);var c:=Vector3(rec.centre[0],0,rec.centre[1])
  var corners:=PackedVector3Array()
  for u:float in [float(rec.start)-.02,float(rec.end)+.02]:
   for d:float in [2.9,7.55]:
    for y:float in [3.9,19.9]:corners.append(c+t*u+n*d+Vector3.UP*y)
  bays.append({"id":rec.id,"t":t,"n":n,"c":c,"u":float(rec.start),"b":bounds_of(corners).grow(.005),"d":float(rec.outer),"w":float(rec.end-rec.start)})
 # Real side walls next to the visitor route. Window-sill, lintel, glass and back pan
 # are formed with the same world frame on the shop wall, collision and canopy.
 for r:Dictionary in read_json(RETURNS):
  var n:=Vector3(r.normal[0],0,r.normal[1]);var t:=Vector3(n.z,0,-n.x)
  var c:=Vector3(r.centre[0],0,r.centre[1]);var corners:=PackedVector3Array()
  for u:float in [-4.72,4.72]:
   for d:float in [-3.22,3.22]:
    for y:float in [.52,3.65]:corners.append(c+t*u+n*d+Vector3.UP*y)
  bays.append({"id":r.id,"window":true,"t":t,"n":n,"c":c,"u":-4.7,"b":bounds_of(corners).grow(.002),"d":0.,"w":9.4})
func candidates(bb:AABB,source:Array)->Array:
 var out:Array=[]
 for b:Dictionary in source:
  if bb.intersects(b.b):out.append(b)
 return out
func slide(p:Vector3,b:Dictionary)->Vector3:
 var r:Vector3=p-b.c;var u:float=r.dot(b.t)-b.u;var d:float=r.dot(b.n);var h:=p.y
 if b.has("window"):
  var wing:=clampf(minf(u,b.w-u)/.42,0.,1.)
  var thickness:=clampf((3.2-absf(d))/2.55,0.,1.)
  var inset:=clampf(minf((h-.54)/.27,(3.62-h)/.39),0.,1.)
  return p-Vector3(b.n)*1.50*wing*thickness*inset
 var blend:=clampf(minf(u,b.w-u)/1.8,0.,1.)
 var edge:=clampf(minf((d-2.91)/3.1,(7.53-d)/.58),0.,1.)
 var amount:=clampf((h-3.91)/.67,0.,1.)*.85+clampf((h-7.2)/2.4,0.,1.)*.43+clampf((h-12.4)/2.1,0.,1.)*.19
 return p-Vector3(b.n)*amount*blend*edge
func p3(p:Vector3,a:Vector3,b:Vector3,c:Vector3)->Vector3:return a*p.x+b*p.y+c*p.z
func split(poly:Array,values:Vector3,pos:float)->Array:
 var low:Array=[];var high:Array=[]
 var a:Vector3=poly[-1];var da:=a.dot(values)-pos
 for b:Vector3 in poly:
  var db:=b.dot(values)-pos
  if (da<-.000002 and db>.000002) or (da>.000002 and db<-.000002):
   var mid:=a.lerp(b,da/(da-db));low.append(mid);high.append(mid)
  if db<=.000002:low.append(b)
  if db>=-.000002:high.append(b)
  a=b;da=db
 return [low,high]
## Subdivide in barycentric space. The exterior and interior copies of a slab,
## plus the rail and collision triangles, use identical world-space break lines.
func cut(verts:PackedVector3Array,bs:Array)->Array:
 var polys:Array=[[Vector3.RIGHT,Vector3.UP,Vector3.BACK]]
 for b:Dictionary in bs:
  var cuts:Array=[[b.t,[b.u,b.u+1.8,b.u+b.w-1.8,b.u+b.w]],[b.n,[2.91,6.01,6.95,7.53]],[Vector3.UP,[3.91,4.58,7.2,9.6,12.4,14.5]]]
  if b.has("window"):cuts=[[b.t,[-4.7,-4.28,4.28,4.7]],[b.n,[-3.2,-.65,.65,3.2]],[Vector3.UP,[.54,.81,3.23,3.62]]]
  for item:Array in cuts:
   var axis:Vector3=item[0];var off:float=axis.dot(b.c)
   var values:=Vector3(verts[0].dot(axis)-off,verts[1].dot(axis)-off,verts[2].dot(axis)-off)
   var minval:=minf(values.x,minf(values.y,values.z));var maxval:=maxf(values.x,maxf(values.y,values.z))
   for k:float in item[1]:
    if k<=minval+.00001 or k>=maxval-.00001:continue
    var next:Array=[]
    for poly:Array in polys:
     var lo:=INF;var hi:=-INF
     for v:Vector3 in poly:var d:=v.dot(values);lo=minf(lo,d);hi=maxf(hi,d)
     if k<lo+.00001 or k>hi-.00001:next.append(poly);continue
     for piece:Array in split(poly,values,k):
      if piece.size()>=3:next.append(piece)
    polys=next
 return polys
func deform(pt:Vector3,bs:Array)->Vector3:
 var result:=pt
 for b:Dictionary in bs:result=slide(result,b)
 return result
func transformed_mesh(src:Mesh,tr:Transform3D,bs:Array)->ArrayMesh:
 var job:=ArrayMesh.new();var changed:=false;var inv:=tr.affine_inverse()
 for surf in src.get_surface_count():
  if src.surface_get_primitive_type(surf)!=Mesh.PRIMITIVE_TRIANGLES:return null
  var a:=src.surface_get_arrays(surf)
  var pos:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
  var norm:PackedVector3Array=a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL]!=null else PackedVector3Array()
  var colors:PackedColorArray=a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR]!=null else PackedColorArray()
  var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV]!=null else PackedVector2Array()
  var uv2:PackedVector2Array=a[Mesh.ARRAY_TEX_UV2] if a[Mesh.ARRAY_TEX_UV2]!=null else PackedVector2Array()
  var tang:PackedFloat32Array=a[Mesh.ARRAY_TANGENT] if a[Mesh.ARRAY_TANGENT]!=null else PackedFloat32Array()
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
  var size:=idx.size() if not idx.is_empty() else pos.size()
  for off in range(0,size,3):
   var ids:=[off,off+1,off+2] if idx.is_empty() else [idx[off],idx[off+1],idx[off+2]]
   var vv:=PackedVector3Array([tr*pos[ids[0]],tr*pos[ids[1]],tr*pos[ids[2]]])
   var local:=candidates(bounds_of(vv).grow(.0002),bs)
   var polys:Array=[[Vector3.RIGHT,Vector3.UP,Vector3.BACK]] if local.is_empty() else cut(vv,local)
   for poly:Array in polys:
    for j in range(1,poly.size()-1):
     var mixv:Array=[poly[0],poly[j],poly[j+1]]
     for w:Vector3 in mixv:
      var vertex:=p3(w,vv[0],vv[1],vv[2])
      var newv:=deform(vertex,local)
      if vertex.distance_squared_to(newv)>.0000001:changed=true
      if not norm.is_empty():
       var oldn:Vector3=p3(w,norm[ids[0]],norm[ids[1]],norm[ids[2]]).normalized()
       if not local.is_empty():
        var column_x:Vector3=deform(vertex+Vector3.RIGHT*.004,local)-newv
        var column_y:Vector3=deform(vertex+Vector3.UP*.004,local)-newv
        var column_z:Vector3=deform(vertex+Vector3.BACK*.004,local)-newv
        var jac:=Basis(column_x*250.,column_y*250.,column_z*250.)
        if absf(jac.determinant())>.00001:
         oldn=(tr.basis.transposed()*jac.inverse().transposed()*tr.basis.inverse().transposed()*oldn).normalized()
       st.set_normal(oldn)
      if not uv.is_empty():st.set_uv(uv[ids[0]]*w.x+uv[ids[1]]*w.y+uv[ids[2]]*w.z)
      if not uv2.is_empty():st.set_uv2(uv2[ids[0]]*w.x+uv2[ids[1]]*w.y+uv2[ids[2]]*w.z)
      if not colors.is_empty():st.set_color(colors[ids[0]]*w.x+colors[ids[1]]*w.y+colors[ids[2]]*w.z)
      if not tang.is_empty():
       var tangent:=Vector3.ZERO
       for k in 3:tangent+=Vector3(tang[4*ids[k]],tang[4*ids[k]+1],tang[4*ids[k]+2])*w[k]
       st.set_tangent(Plane(tangent.normalized(),tang[4*ids[0]+3]))
      st.add_vertex(inv*newv)
  st.index();st.set_material(src.surface_get_material(surf));st.commit(job)
  job.surface_set_name(job.get_surface_count()-1,src.surface_get_name(surf) if src is ArrayMesh else "")
 if not changed:return null
 LOD.append_for_distance(job)
 return job
func transform_faces(faces:PackedVector3Array,tr:Transform3D,bs:Array)->PackedVector3Array:
 var out:=PackedVector3Array();var changed:=false;var inverse:=tr.affine_inverse()
 for i in range(0,faces.size(),3):
  var vv:=PackedVector3Array([tr*faces[i],tr*faces[i+1],tr*faces[i+2]])
  var local:=candidates(bounds_of(vv).grow(.0001),bs)
  if local.is_empty():out.append(faces[i]);out.append(faces[i+1]);out.append(faces[i+2]);continue
  for poly:Array in cut(vv,local):
   for j in range(1,poly.size()-1):
    for w:Vector3 in [poly[0],poly[j],poly[j+1]]:
     var vertex:=p3(w,vv[0],vv[1],vv[2]);var final:=deform(vertex,local)
     if final.distance_squared_to(vertex)>.0000001:changed=true
     out.append(inverse*final)
 return out if changed else PackedVector3Array()
func make_override(src:String,id:String,bs:Array):
 var scn:PackedScene=load(src);var cell:Node=scn.instantiate()
 var externs=PackedStringArray(['[ext_resource type="PackedScene" path="'+src+'" id="0"]'])
 var changes=PackedStringArray(['[node name="'+str(cell.name)+'" instance=ExtResource("0")]'])
 for n in cell.find_children("*","",true,false):
  if not n is Node3D:continue
  var tr:Transform3D=Transform3D.IDENTITY;var a:Node=n
  while a and a is Node3D:tr=a.transform*tr;a=a.get_parent()
  var prop:="";var replacement:Resource;var typ:=""
  if n is MeshInstance3D:
   var local:=candidates((tr*n.get_aabb()).grow(.006),bs)
   if local.is_empty() or not n.mesh:continue
   replacement=transformed_mesh(n.mesh,tr,local);prop="mesh";typ="ArrayMesh"
  elif n is MultiMeshInstance3D:
   var local:=candidates((tr*n.get_aabb()).grow(.006),bs)
   if local.is_empty() or not n.multimesh:continue
   # Guard and edge elements packaged as identical posts retain their original mesh.
   # Move each small instance and align its local axis with the revised contour.
   var old:MultiMesh=n.multimesh;var mm:MultiMesh=old.duplicate();var did:=false
   # Exported wall and deck batches often hold a single world-coordinate mesh
   # on the identity transform. Their pivot is at the origin outside this bay.
   if old.instance_count==1:
    var local_to_world:=tr*old.get_instance_transform(0)
    var hit:=candidates((local_to_world*old.mesh.get_aabb()).grow(.004),local)
    if not hit.is_empty():
     var bent:=transformed_mesh(old.mesh,local_to_world,hit)
     if bent:
      mm.mesh=bent;did=true
      var custom:=old.custom_aabb
      if custom.has_volume():mm.custom_aabb=custom.grow(1.51)
   for k in old.instance_count:
    if did and old.instance_count==1:break
    var t:=old.get_instance_transform(k);var g:=tr*t
    var goal:=deform(g.origin,local)
    if goal.distance_squared_to(g.origin)>.0000001:
     var direction=deform(g.origin+g.basis.x*.04,local)-goal
     var tform=Transform3D(g.basis,goal)
     if direction.length_squared()>.000001 and absf(g.basis.x.normalized().dot(Vector3.UP))<.16:
      tform.basis=Basis(Vector3.UP,atan2(g.basis.x.z,g.basis.x.x)-atan2(direction.z,direction.x))*g.basis
     mm.set_instance_transform(k,tr.affine_inverse()*tform);did=true
   if did:replacement=mm;prop="multimesh";typ="MultiMesh"
  elif n is CollisionShape3D and n.shape is ConcavePolygonShape3D:
   var original:PackedVector3Array=n.shape.get_faces()
   if original.is_empty():continue
   var local:=candidates((tr*bounds_of(original)).grow(.002),bs)
   if local.is_empty():continue
   var result:=transform_faces(original,tr,local)
   if not result.is_empty():
    var shape:=ConcavePolygonShape3D.new();shape.backface_collision=n.shape.backface_collision;shape.set_faces(result);replacement=shape;prop="shape";typ="ConcavePolygonShape3D"
  elif n is CollisionShape3D and n.shape is BoxShape3D:
   var extent:Vector3=n.shape.size*.5;var bound:=AABB(-extent,extent*2);var local:=candidates((tr*bound).grow(.002),bs)
   if local.is_empty():continue
   var box:=BoxMesh.new();box.size=extent*2
   var result:=transform_faces(box.get_faces(),tr,local)
   if not result.is_empty():
    var shape:=ConcavePolygonShape3D.new();shape.backface_collision=true;shape.set_faces(result);replacement=shape;prop="shape";typ="ConcavePolygonShape3D"
  elif n is OccluderInstance3D and n.occluder:
   var local:=candidates((tr*n.get_aabb()).grow(.002),bs)
   if local.is_empty():continue
   var vs:PackedVector3Array=n.occluder.get_vertices();var ids:PackedInt32Array=n.occluder.get_indices();var faces:=PackedVector3Array()
   for k in ids:faces.append(vs[k])
   var moved:=transform_faces(faces,tr,local)
   if not moved.is_empty():
    var oc:=ArrayOccluder3D.new();var seq:=PackedInt32Array();seq.resize(moved.size());for k in seq.size():seq[k]=k
    oc.set_arrays(moved,seq);replacement=oc;prop="occluder";typ="ArrayOccluder3D"
  if not replacement:continue
  serial+=1;var fname:=DEST+id+"-"+str(serial)+".res"
  assert(ResourceSaver.save(replacement,fname,ResourceSaver.FLAG_COMPRESS)==OK)
  var num:=str(externs.size())
  externs.append('[ext_resource type="'+typ+'" path="'+fname+'" id="'+num+'"]')
  # Parent paths are relative to the original cell root, so colliders keep collision masks and owners.
  changes.append('[node name="'+str(n.name)+'" parent="'+str(cell.get_path_to(n.get_parent()))+'" index="'+str(n.get_index())+'"]\n'+prop+' = ExtResource("'+num+'")')
  details[typ]=int(details.get(typ,0))+1
 if changes.size()>1:
  var fname:=DEST+id+".tscn";var f:=FileAccess.open(fname,FileAccess.WRITE)
  f.store_string('[gd_scene load_steps='+str(externs.size()+1)+' format=3]\n\n'+'\n'.join(externs)+'\n\n'+'\n\n'.join(changes)+'\n');f.close()
  index[id]=fname
 cell.free()
func run():
 stage=OS.get_cmdline_user_args()[0];setup_bays()
 DirAccess.make_dir_recursive_absolute(DEST)
 var data:=FileAccess.open_compressed("res://assets/v43/stream/world-routes.dat",FileAccess.READ,FileAccess.COMPRESSION_ZSTD).get_var(false) as Dictionary
 var ids:Array=data.paths.keys();ids.sort()
 for id:String in ids:
  var bits:=id.split("_")
  if bits.size()!=4 or bits[0] not in ["shell","physics","detail","interior"]:continue
  var ix:=int(bits[2]);var iz:=int(bits[3])
  var bb:=AABB(Vector3(ix*48.-.08,-10.,iz*48.-.08),Vector3(48.16,40.,48.16))
  var bs:=candidates(bb,bays)
  if not bs.is_empty():make_override(data.paths[id],id,bs)
 index=preload("res://authoring/v44/resort/flatten.gd").flatten(index)
 var f:=FileAccess.open("res://assets/v44/resort/shell-index.json",FileAccess.WRITE);f.store_string(JSON.stringify(index));f.close()
 var d:=FileAccess.open(stage+"/warping.json",FileAccess.WRITE);d.store_string(JSON.stringify({"changed_resources":details,"cells":index,"regions":bays.size()}," "));d.close()
 print("Rebuilt daylight bays ",index.size()," resources ",details);quit()
