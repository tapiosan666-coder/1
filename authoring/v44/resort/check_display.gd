extends SceneTree
## Raycast the actual render triangles, including world-space single-instance MultiMeshes.
## Exclude staged merchandise and the new glazing; this compares the bearing walls behind them.
var rays:Array=[]
var limits:Array=[]
func study(mesh:Mesh,tr:Transform3D):
 var bounds:=(tr*mesh.get_aabb()).grow(.005);var ids:Array=[]
 for i in rays.size():
  if bounds.intersects_segment(rays[i][0],rays[i][1]):ids.append(i)
 if ids.is_empty():return
 var faces:=mesh.get_faces();var inverse:=tr.affine_inverse()
 for idx:int in ids:
  var a:Vector3=inverse*rays[idx][0];var b:Vector3=inverse*rays[idx][1]
  for k in range(0,faces.size(),3):
   var hit=Geometry3D.segment_intersects_triangle(a,b,faces[k],faces[k+1],faces[k+2])
   if hit!=null:limits[idx]=minf(limits[idx],Vector3(rays[idx][0]).distance_to(tr*hit))
func survey(path:String):
 var cell:=load(path).instantiate() as Node
 for n in cell.find_children("*","",true,false):
  if not (n is MeshInstance3D or n is MultiMeshInstance3D):continue
  var tr:=Transform3D.IDENTITY;var child=n
  while child and child is Node3D:tr=child.transform*tr;child=child.get_parent()
  if n is MeshInstance3D and n.mesh:study(n.mesh,tr)
  if n is MultiMeshInstance3D and n.multimesh:
   var mm:MultiMesh=n.multimesh;var bound:AABB=(tr*n.get_aabb()).grow(.005);var seen:=false
   for ray:Array in rays:
    if bound.intersects_segment(ray[0],ray[1]):seen=true;break
   if seen:
    for i in mm.instance_count:study(mm.mesh,tr*mm.get_instance_transform(i))
 cell.free()
func _initialize():
 var output:=OS.get_cmdline_user_args()[0]
 var model:Dictionary=FileAccess.open_compressed("res://assets/v43/stream/world-routes.dat",FileAccess.READ,FileAccess.COMPRESSION_ZSTD).get_var(false)
 var changes:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/v44/resort/shell-index.json"))
 var results:Array=[]
 for rec:Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://authoring/v44/resort/returns.json")):
  var c:=Vector3(rec.centre[0],0.,rec.centre[1]);var n:=Vector3(rec.normal[0],0.,rec.normal[1]);var t:=Vector3(n.z,0,-n.x)
  rays.clear()
  for u:float in [-2.,0.,2.]:
   for h:float in [1.42,2.21]:
    var q:=c+t*u+Vector3.UP*h;rays.append([q+n*.83,q-n*2.10])
  var rows:Array=[]
  for after in [false,true]:
   limits=[];limits.resize(rays.size());limits.fill(100.)
   for id:String in changes:
    var b:=id.split("_");var tile:=Vector2i(int(b[2]),int(b[3]));var local:=Vector2i(floori(c.x/48.),floori(c.z/48.))
    if maxi(absi(tile.x-local.x),absi(tile.y-local.y))>1 or b[0] not in ["shell","interior","detail"]:continue
    survey(changes[id] if after else model.paths[id])
   rows.append(limits.duplicate())
  var moved:Array=[]
  for i in rays.size():moved.append(snappedf(rows[1][i]-rows[0][i],.001))
  results.append({"store":rec.id,"front_wall_v43_m":rows[0],"front_wall_v44_m":rows[1],"recess_delta_m":moved,"passed":moved.min()>=1.35 and moved.max()<1.7})
 var file:=FileAccess.open(output,FileAccess.WRITE);file.store_string(JSON.stringify(results," "));file.close()
 print("C wall measurements ",JSON.stringify(results));quit()
