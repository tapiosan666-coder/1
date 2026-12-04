extends SceneTree
## Match the lacquered shelf carcass in the installed spatial assets against the tenant fixture schedule.
var grid:Dictionary={}
var found:Dictionary={}
var plane_faces:Array=[]
func viz(n:Node,base:Transform3D,template_mode:=false)->void:
	var xf:=base
	if n is Node3D:xf=base*n.transform
	var m:Mesh;var mm:MultiMesh
	if n is MeshInstance3D:m=n.mesh
	elif n is MultiMeshInstance3D:mm=n.multimesh;m=mm.mesh
	if is_instance_valid(m):
		var box:=m.get_aabb()
		if (box.size-Vector3(2.01,2.10,.94)).length()<.035:
			if template_mode:
				var arr:=m.get_faces()
				for i in range(0,arr.size(),3):
					var a:=xf*arr[i];var b:=xf*arr[i+1];var c:=xf*arr[i+2]
					if a.y<.26 or a.y>1.82 or absf(a.y-b.y)>.003 or absf(b.y-c.y)>.003:continue
					if absf((b-a).cross(c-a).y)<.0001:continue
					plane_faces.append([a.x,a.z,b.x,b.z,c.x,c.z,a.y])
			else:
				for i in (mm.instance_count if mm else 1):
					var tx:Transform3D=xf*mm.get_instance_transform(i) if mm else xf
					# The center of the source carcass is exactly 1.05 m above its installed floor.
					var center:=tx*box.get_center()
					var key:=Vector2i(roundi(center.x),roundi(center.z))
					for h in grid.get(key,[]):
						var p:Array=h.p
						if Vector3(center.x-p[0],center.y-p[1]-1.05,center.z-p[2]).length()>.05:continue
						if tx.basis.z.normalized().dot(Vector3(h.n[0],0,h.n[1]))<.995:continue
						found[h.id]=true
	for c in n.get_children():viz(c,xf,template_mode)
func data(s:String):return JSON.parse_string(FileAccess.get_file_as_string(s))
func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	var hosts:Array=data(args[0]);var paths:Dictionary={}
	var targets:Dictionary={}
	for item:Dictionary in hosts:
		var h:Dictionary=item.h
		var k:=Vector2i(roundi(h.p[0]),roundi(h.p[2]))
		if not grid.has(k):grid[k]=[]
		grid[k].append(h)
		targets[Vector3i(floori(h.p[0]/48.),int(h.level),floori(h.p[2]/48.))]=true
	var clean:Dictionary=data("res://source/v40_stream/clean.json")
	var overrides:Dictionary=data("res://assets/v40/stream/world-overrides.json")
	var invalid:Array=data("res://source/v32/cache-policy.json").invalid_v31_scene_ids
	var prepared:Dictionary=data("res://assets/v40/stream/es_cells/index.json") if FileAccess.file_exists("res://assets/v40/stream/es_cells/index.json") else {}
	for z:Dictionary in data("res://assets/v30/world/index.json").zones:
		if z.tier!="interior" or not targets.has(Vector3i(z.x,z.level,z.z)):continue
		var path:String=z.path
		var repaired:="res://assets/v32/world/"+str(z.id)+".scn"
		var previous:="res://assets/v31/world/"+str(clean.namespace)+"/"+str(z.id)+".scn"
		if overrides.has(z.id):path=overrides[z.id]
		elif invalid.has(z.id) and ResourceLoader.exists(repaired):path=repaired
		elif ResourceLoader.exists(previous):path=previous
		if clean.rows.has(z.id) and clean.rows[z.id][0]==path and clean.rows[z.id][1]!="":path=clean.rows[z.id][1]
		paths[prepared.get(z.id,path)]=true
	var sales:Dictionary=data("res://assets/v40retail/sales/manifest.json").stores
	for item:Dictionary in hosts:
		var id:String=item.h.store_id
		if sales.has(id):
			for j in int(sales[id].parts):paths["res://assets/v40retail/sales/%s-%02d.scn"%[id,j]]=true
	for path:String in paths:
		var packed:=load(path) as PackedScene
		if not packed:printerr("Unreadable shelf host cell ",path);quit(2);return
		var scene:=packed.instantiate();viz(scene,Transform3D.IDENTITY);scene.free()
	var original=load("res://assets/v21/models/fixture_cold_case.glb").instantiate()
	viz(original,Transform3D.IDENTITY,true);original.free()
	var output:=FileAccess.open(args[1],FileAccess.WRITE)
	output.store_string(JSON.stringify({"renderer":RenderingServer.get_video_adapter_name(),"checked":hosts.size(),"found":found.keys(),"surfaces":plane_faces,"cells":paths.size()}))
	output.close();print("COLD SHELF HOSTS ",found.size(),"/",hosts.size()," native faces ",plane_faces.size());quit()
