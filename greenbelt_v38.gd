extends Node3D
## Low-cost distant silhouettes remain visible from terraces across floor streaming boundaries.
func setup(rows:Array)->void:
 var mesh:=QuadMesh.new()
 var surface:=ShaderMaterial.new()
 surface.shader=load("res://assets/v38/greenbelt.gdshader")
 surface.set_shader_parameter("canopy_atlas",load("res://assets/v38/surfaces/canopy-atlas.png"))
 mesh.material=surface
 var grid:Dictionary={}
 for r:Array in rows:
  var sector:=Vector2i(floori(r[0]/56.),floori(r[1]/56.))
  if not grid.has(sector):grid[sector]=[]
  grid[sector].append(r)
 for k:Vector2i in grid:
  var group:Array=grid[k]
  var centre:=Vector3((k.x+.5)*56.,0.,(k.y+.5)*56.)
  var set_of_trees:=MultiMesh.new()
  set_of_trees.transform_format=MultiMesh.TRANSFORM_3D;set_of_trees.use_custom_data=true
  set_of_trees.mesh=mesh;set_of_trees.instance_count=group.size()
  var close_trees:=MultiMesh.new()
  close_trees.transform_format=MultiMesh.TRANSFORM_3D
  close_trees.mesh=load("res://assets/v38/library/tree_small_02-0.res")
  close_trees.instance_count=group.size()
  var bounds:=AABB()
  for i in group.size():
   var r:Array=group[i];var pos:=Vector3(r[0],r[4],r[1])-centre
   var h:=float(r[2])
   set_of_trees.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*h),pos))
   close_trees.set_instance_transform(i,Transform3D(Basis(Vector3.UP,r[3]*2.16).scaled_local(Vector3.ONE*h),pos))
   set_of_trees.set_instance_custom_data(i,Color(float(r[3]),0,0,1))
   var canopy:=AABB(pos-Vector3(h*.55,.15,h*.55),Vector3(h*1.1,h*1.2,h*1.1))
   bounds=canopy if i==0 else bounds.merge(canopy)
  set_of_trees.custom_aabb=bounds
  close_trees.custom_aabb=bounds
  var near:=MultiMeshInstance3D.new();near.multimesh=close_trees;near.position=centre
  near.visibility_range_end=56.;near.visibility_range_end_margin=1.6
  add_child(near)
  var trees:=MultiMeshInstance3D.new();trees.multimesh=set_of_trees;trees.position=centre
  trees.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;trees.visibility_range_begin=55.;trees.visibility_range_begin_margin=1.6;trees.visibility_range_end=520.
  add_child(trees)
