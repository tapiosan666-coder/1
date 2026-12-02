extends SceneTree
## Bake the common outdoor and rooftop tree to the path referenced by planted cells.
const TREE := "res://assets/v38/library/tree_small_02-0.res"
const SURFACE := "res://assets/v41/daylight/leaves.tres"

func _initialize() -> void:
	var input := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.READ)
	var count := input.get_32()
	var indices := input.get_32()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=input.get_buffer(12*count).to_vector3_array()
	arrays[Mesh.ARRAY_NORMAL]=input.get_buffer(12*count).to_vector3_array()
	var pigment := input.get_buffer(12*count).to_vector3_array()
	var colors := PackedColorArray()
	for rgb in pigment: colors.append(Color(rgb.x,rgb.y,rgb.z,1.))
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_TEX_UV]=input.get_buffer(8*count).to_vector2_array()
	arrays[Mesh.ARRAY_INDEX]=input.get_buffer(4*indices).to_int32_array()
	var source := ImporterMesh.new()
	source.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, load(SURFACE))
	source.generate_lods(42.,.25,[])
	var mesh := source.get_mesh()
	mesh.resource_name="Courtyard zelkova"
	var uid := ResourceLoader.get_resource_uid(TREE)
	var result := ResourceSaver.save(mesh,TREE,ResourceSaver.FLAG_COMPRESS)
	if result==OK and uid!=ResourceUID.INVALID_ID: result=ResourceSaver.set_uid(TREE,uid)
	quit(result)
