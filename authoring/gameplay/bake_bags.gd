extends SceneTree
## Bake the existing satchel and a gusseted shopping carrier into the same rig space as the shared body.
var surface:SurfaceTool
var bone:=0
var colour:=Color.WHITE
func _initialize()->void:call_deferred("run")
func run()->void:
 var folder:="res://assets/gameplay"
 surface=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
 var bag:Node3D=load("res://assets/v18/models/crossbody_bag.glb").instantiate()
 root.add_child(bag)
 for part:MeshInstance3D in bag.find_children("*","MeshInstance3D",true,false):
  var hue:=Color("66574f")
  if "Oak" in str(part.name):hue=Color("97765d")
  elif "graphite" in str(part.name):hue=Color("403932")
  elif "champagne" in str(part.name):hue=Color("b79c68")
  var tr:=part.global_transform
  tr.origin.y+=.97
  append_mesh(part.mesh,tr,hue,0)
 write(folder+"/satchel.res")
 surface=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
 # Flat bottom, folded side gussets, doubled lip, two eyeleted cord handles.
 var centre:=Vector3(.226,.465,-.004)
 var base:Array[Vector3]=[]
 var lip:Array[Vector3]=[]
 var rim:Array[Vector3]=[]
 for xy:Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(.94,0),Vector2(1,1),Vector2(-1,1),Vector2(-.94,0)]:
  base.append(centre+Vector3(xy.x*.119,0,xy.y*.053))
  lip.append(centre+Vector3(xy.x*.127,.213,xy.y*.059))
  rim.append(centre+Vector3(xy.x*.125,.205,xy.y*.057))
 bone=4
 for i in 6:
  var j:=(i+1)%6
  colour=Color("c09c71") if i in [0,3] else Color("a78461")
  # Both faces are deliberately present; the open bag is visible from above.
  quad(base[j],base[i],lip[i],lip[j]);quad(lip[j],lip[i],base[i],base[j])
  colour=Color("e1c59e");quad(lip[i],rim[i],rim[j],lip[j])
  colour=Color("b19873");tri(centre,base[i],base[j])
 for side:float in [-1.,1.]:
  var y:=centre.y+.215
  var z:=centre.z+side*.050
  var prev:=Vector3(centre.x-.058,y,z)
  for k in range(1,14):
   var u:=float(k)/13.
   var pos:=Vector3(centre.x-.058+u*.116,y+sin(PI*u)*.097,z+sin(PI*u)*side*.016)
   var line:=CylinderMesh.new();line.top_radius=.0032;line.bottom_radius=.0032;line.radial_segments=6;line.rings=0;line.height=prev.distance_to(pos)
   var dir:Vector3=(pos-prev).normalized()
   var axis:=Vector3.UP.cross(dir)
   var orient:=Basis.IDENTITY if axis.length_squared()<.00001 else Basis(axis.normalized(),acos(clampf(dir.y,-1,1)))
   append_mesh(line,Transform3D(orient,(prev+pos)*.5),Color("574e46"),4)
   prev=pos
  # Original two-bar print on the kraft panel.
  colour=Color("686e66")
  for k in 2:
   var c:=centre+Vector3(-.016,.108+k*.009,side*.0585)
   var w:=.046 if k==0 else .030
   var a:=c+Vector3(-w,0,0);var b:=c+Vector3(w,0,0);var e:=c+Vector3(0,.003,0)
   quad(a,b,b+e-c,a+e-c);quad(b,a,a+e-c,b+e-c)
 write(folder+"/carrier.res")
 bag.queue_free();await process_frame;quit()
func append_mesh(mesh:Mesh,tr:Transform3D,tint:Color,bind:int)->void:
 bone=bind;colour=tint
 for s in mesh.get_surface_count():
  var arr:=mesh.surface_get_arrays(s);var pos:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
  var normal:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
  var indices:PackedInt32Array=arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX]!=null else PackedInt32Array(range(pos.size()))
  for i in indices:vertex(tr*pos[i],(tr.basis*normal[i]).normalized())
func vertex(p:Vector3,n:Vector3)->void:
 surface.set_normal(n);surface.set_color(Color(colour.r,colour.g,colour.b,0));surface.set_uv(Vector2(bone,bone));surface.set_uv2(Vector2.ZERO);surface.add_vertex(p)
func tri(a:Vector3,b:Vector3,c:Vector3)->void:
 var n:Vector3=(c-a).cross(b-a).normalized()
 vertex(a,n);vertex(b,n);vertex(c,n)
func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3)->void:tri(a,b,c);tri(a,c,d)
func write(path:String)->void:
 surface.index();ResourceSaver.save(surface.commit(),path,ResourceSaver.FLAG_COMPRESS)
