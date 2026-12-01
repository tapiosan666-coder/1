extends SceneTree
## Repack only opaque, fixed surfaces with identical material uniforms, draw
## flags and object transforms. Physics, labels and door/ES apertures stay native.
const TARGET:="res://assets/v40/stream/"
const CORE:=AABB(Vector3(-230,-8,-45),Vector3(80,38,64))
var signatures:Dictionary={}
var changed:Dictionary={}
var count:Dictionary={"surface_draws_saved":0,"source_triangles_batched":0,"shadow_candidates_covered":0,"eligible_zones":0}
var shelter:Node
class Source:
	extends Node3D
	func read_json(path:String)->Variant:return JSON.parse_string(FileAccess.get_file_as_string(path))

func material_key(mat:Material)->String:
	if mat==null:return ""
	if signatures.has(mat):return signatures[mat]
	var key:=""
	if mat is ShaderMaterial and mat.shader!=null and mat.next_pass==null:
		var shader:Shader=mat.shader
		# These architectural finishes use world-space / mesh coordinates. They
		# have no instance variation, transparent sorting, or vertex animation.
		if shader.resource_path.get_file() in ["wall_finish_v29.gdshader","mall_floor_v29.gdshader","surface_v14.gdshader","physical.gdshader","pbr_v10.gdshader","roof_finish_v29.gdshader","metal_v10.gdshader"] and not "ALPHA" in shader.code:
			var signature:Array=[shader.resource_path,mat.render_priority]
			for parameter in shader.get_shader_uniform_list():
				var value=mat.get_shader_parameter(parameter.name)
				signature.append(value.resource_path if value is Resource else value)
			key=var_to_bytes(signature).hex_encode()
	signatures[mat]=key
	return key

func batch_key(n:MeshInstance3D)->String:
	if n.mesh is not ArrayMesh or n.mesh.get_surface_count()!=1 or n.mesh.surface_get_primitive_type(0)!=Mesh.PRIMITIVE_TRIANGLES:return ""
	if n.transform!=Transform3D.IDENTITY or n.mesh.get_blend_shape_count()!=0 or n.mesh.shadow_mesh!=null:return ""
	if n.material_overlay!=null or not n.mesh.get("_surfaces")[0].get("lods",[]).is_empty() or n.get_child_count() or not n.visible:return ""
	if n.visibility_range_begin!=0 or n.visibility_range_end!=0 or n.get_script()!=null or n.get_meta_list().size():return ""
	if n.custom_aabb!=AABB() or n.mesh.custom_aabb!=AABB():return ""
	var signature:=material_key(n.get_active_material(0))
	if signature.is_empty():return ""
	return signature+"/"+str([n.mesh.surface_get_format(0),n.layers,n.cast_shadow,n.gi_mode,n.extra_cull_margin,n.ignore_occlusion_culling,n.lod_bias,n.transparency])

func merge(nodes:Array)->void:
	var initial:MeshInstance3D=nodes[0]
	var originals:Array=initial.mesh.surface_get_arrays(0)
	var arrays:Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	for slot in Mesh.ARRAY_MAX:
		if originals[slot]!=null:arrays[slot]=originals[slot].slice(0,0)
	var vertices:=0
	var triangles:=0
	for n:MeshInstance3D in nodes:
		var source:Array=n.mesh.surface_get_arrays(0)
		var positions:PackedVector3Array=source[Mesh.ARRAY_VERTEX]
		for slot in Mesh.ARRAY_MAX:
			if source[slot]==null:continue
			if slot==Mesh.ARRAY_INDEX:
				var indices:PackedInt32Array=source[slot]
				for i in indices.size():indices[i]+=vertices
				arrays[slot].append_array(indices)
			else:arrays[slot].append_array(source[slot])
		vertices+=positions.size()
		triangles+=(source[Mesh.ARRAY_INDEX].size() if source[Mesh.ARRAY_INDEX]!=null else positions.size())/3
	var combined:=ArrayMesh.new()
	combined.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},int(initial.mesh.surface_get_format(0)) & (Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES | Mesh.ARRAY_FLAG_USE_2D_VERTICES))
	combined.surface_set_material(0,initial.get_active_material(0))
	initial.mesh=combined
	for i in range(1,nodes.size()):nodes[i].free()
	count.surface_draws_saved+=nodes.size()-1
	count.source_triangles_batched+=triangles

func pack_region(path:String)->void:
	# v30 raw cells still run mesh-path based tenant retirement. Skip them.
	if path.contains("/v30/world/"):return
	var root_node:Node3D=load(path).instantiate()
	var groups:Dictionary={}
	var id:=path.get_file().get_basename()
	var modified:=false
	for n in root_node.get_children():
		if n is not MeshInstance3D:continue
		var bounds:AABB=n.transform*n.get_aabb()
		if bounds.intersects(CORE):continue # Reconstructed B flight mouths
		var key:=batch_key(n)
		if key.is_empty():continue
		if n.layers==1 and n.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON and shelter.under_opaque_roof(bounds):
			n.layers=shelter.COVER_LAYER
			key+="under_roof"
			modified=true
			count.shadow_candidates_covered+=1
		if not groups.has(key):groups[key]=[]
		groups[key].append(n)
	for nodes:Array in groups.values():
		if nodes.size()<2:continue
		merge(nodes)
		modified=true
	if modified:
		var dest:=TARGET+"shells/"+id+".scn"
		var result:=PackedScene.new()
		if result.pack(root_node)!=OK or ResourceSaver.save(result,dest,ResourceSaver.FLAG_COMPRESS)!=OK:
			push_error("Packing failed for "+id)
			quit(2)
		else:changed[id]=dest
	count.eligible_zones+=1
	root_node.free()

func _initialize()->void:call_deferred("run")
func run()->void:
	if RenderingServer.get_video_adapter_name().is_empty():quit(2);return
	var source:=Source.new()
	root.add_child(source)
	var sun:=DirectionalLight3D.new()
	sun.name="Daylight"
	source.add_child(sun)
	shelter=load("res://sun_cover_v39.gd").new()
	source.add_child(shelter)
	shelter.setup(source)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TARGET+"shells"))
	var args:=OS.get_cmdline_user_args()
	var paths:Array=JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	for path:String in paths:pack_region(path)
	count["changed_cells"]=changed.size()
	var manifest:=FileAccess.open(TARGET+"world-overrides.json",FileAccess.WRITE)
	manifest.store_string(JSON.stringify(changed,""));manifest.close()
	var report:=FileAccess.open(args[1],FileAccess.WRITE)
	report.store_string(JSON.stringify(count," "));report.close()
	print("SHELL_BATCH ",count)
	source.free()
	quit()
