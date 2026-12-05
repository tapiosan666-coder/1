extends SceneTree
## Re-seat the native instances AND their matching collision shapes according to
## the seven editable retail placements. All coordinates here are in shop metres.
const PLAN := "res://authoring/arcades/market-plan.json"
const SALES := "res://source/v32/sales-design.json"
const NATIVE := "res://assets/v40retail/sales/"
const BAYS := "res://assets/v44/stream/shop-bays/index.json"
const COMPILED := "res://assets/v36/sales.dat"
const CATALOG := "res://assets/v36/catalog-index.json"
var moves: Dictionary
var visuals: Dictionary
var collisions: Dictionary
var finished_visuals: Dictionary
var finished_collisions: Dictionary

func read_file(path:String):
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func write_file(path:String, text:String):
	var f := FileAccess.open(path,FileAccess.WRITE)
	f.store_string(text)
	f.close()

func xform(n:Node3D) -> Transform3D:
	var result := n.transform
	var parent := n.get_parent()
	while parent is Node3D:
		result = parent.transform * result
		parent = parent.get_parent()
	return result

func placement_at(centre:Vector3, anchor:String)->String:
	var xz:=Vector2(centre.x,centre.z)
	for id: String in moves:
		var p: Array=moves[id][anchor]
		if xz.distance_to(Vector2(p[0],p[1]))<.05: return id
	return ""

func adjustment(id:String)->Transform3D:
	var move: Dictionary=moves[id]
	var turn:=Basis(Vector3.UP,deg_to_rad(float(move.turn_deg)))
	var src:=Vector3(move["from"][0],0,move["from"][1])
	var dest:=Vector3(move.to[0],0,move.to[1])
	return Transform3D(turn,dest-turn*src)

func fit_part(path:String,bounds:Dictionary):
	var root3d:Node3D=load(path).instantiate()
	var changed:=false
	for node: MultiMeshInstance3D in root3d.find_children("*","MultiMeshInstance3D",true,false):
		var mm:=node.multimesh
		var local:=xform(node)
		var original:=mm.mesh.get_aabb()
		var revised:MultiMesh
		var extent:AABB
		for j in mm.instance_count:
			var transform:=mm.get_instance_transform(j)
			var id:=placement_at(local*transform*original.get_center(),"from")
			if not id.is_empty():
				if not revised: revised=mm.duplicate(false)
				transform=local.affine_inverse()*adjustment(id)*local*transform
				revised.set_instance_transform(j,transform)
				visuals[id]=int(visuals.get(id,0))+1
			var finished_id:=placement_at(local*transform*original.get_center(),"to")
			if not finished_id.is_empty():finished_visuals[finished_id]=true
			var bb:=transform*original
			extent=bb if j==0 else extent.merge(bb)
		if revised:
			revised.custom_aabb=extent.grow(.05)
			node.multimesh=revised
			node.custom_aabb=AABB()
			changed=true
	for shape:CollisionShape3D in root3d.find_children("*","CollisionShape3D",true,false):
		var world:=xform(shape)
		var id:=placement_at(world*shape.shape.get_debug_mesh().get_aabb().get_center(),"from")
		if not id.is_empty():
			shape.transform=xform(shape.get_parent()).affine_inverse()*adjustment(id)*world
			collisions[id]=int(collisions.get(id,0))+1
			changed=true
		var finished_id:=placement_at(xform(shape)*shape.shape.get_debug_mesh().get_aabb().get_center(),"to")
		if not finished_id.is_empty():finished_collisions[finished_id]=true
	if changed:
		if bounds.has(path):
			var shape_bounds:AABB
			var first:=true
			for geom:MultiMeshInstance3D in root3d.find_children("*","MultiMeshInstance3D",true,false):
				var b:=xform(geom)*geom.multimesh.get_aabb()
				shape_bounds=b if first else shape_bounds.merge(b)
				first=false
			var centre:=shape_bounds.get_center()
			bounds[path]=[centre.x,centre.z,Vector2(shape_bounds.size.x,shape_bounds.size.z).length()*.5]
		root3d.scene_file_path=""
		var packed:=PackedScene.new()
		assert(packed.pack(root3d)==OK)
		assert(ResourceSaver.save(packed,path,ResourceSaver.FLAG_COMPRESS)==OK)
	root3d.free()

func _initialize(): bake.call_deferred()
func bake():
	if RenderingServer.get_video_adapter_name().is_empty():
		push_error("Use the Vulkan renderer to read retained MultiMesh buffers.");quit(2);return
	moves=read_file(PLAN)
	var bays:Dictionary=read_file(BAYS)
	var paths:Array=bays.paths["C1F-CSE-3"].duplicate()
	# Keep the unsplit source batches in sync for the next native bay rebuild.
	for i in 5:
		var path:=NATIVE+"C1F-CSE-3-%02d.scn"%i
		if path not in paths: paths.append(path)
	for path:String in paths:fit_part(path,bays.bounds)
	assert(finished_visuals.size()==moves.size() and finished_collisions.size()==moves.size())
	if not visuals.is_empty():
		write_file(BAYS,JSON.stringify(bays))
	var src=read_file(SALES)
	var f:=FileAccess.open_compressed(COMPILED,FileAccess.WRITE,FileAccess.COMPRESSION_ZSTD)
	f.store_var(src)
	f.close()
	f=FileAccess.open_compressed(COMPILED,FileAccess.READ,FileAccess.COMPRESSION_ZSTD)
	assert(f.get_var(false)==src)
	f.close()
	var sha:=FileAccess.get_sha256(SALES)
	var index:Dictionary=read_file(CATALOG)
	index[SALES].sha256=sha
	write_file(CATALOG,JSON.stringify(index," "))
	var manifest:Dictionary=read_file(NATIVE+"manifest.json")
	manifest.inputs[SALES]=sha
	write_file(NATIVE+"manifest.json",JSON.stringify(manifest))
	print("Fitted retail placements ",visuals," corresponding collision ",collisions)
	quit()
