extends SubViewportContainer
## Use the in-world skin and pose for the character chosen in the field guide.
func prepare(mesh:Mesh, surface:ShaderMaterial)->void:
 custom_minimum_size=Vector2(258,242)
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 stretch=true
 var view:=SubViewport.new()
 view.size=Vector2i(320,300)
 view.own_world_3d=true
 view.render_target_update_mode=SubViewport.UPDATE_ONCE
 view.msaa_3d=Viewport.MSAA_2X
 add_child(view)
 var environment:=Environment.new()
 environment.background_mode=Environment.BG_COLOR
 environment.background_color=Color("#394953")
 environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 environment.ambient_light_color=Color("#f2ede4")
 environment.ambient_light_energy=.60
 var surroundings:=WorldEnvironment.new()
 surroundings.environment=environment
 view.add_child(surroundings)
 var portrait:=MultiMesh.new()
 portrait.transform_format=MultiMesh.TRANSFORM_3D
 portrait.use_custom_data=true
 portrait.mesh=mesh
 portrait.instance_count=1
 portrait.set_instance_transform(0,Transform3D.IDENTITY)
 portrait.set_instance_custom_data(0,Color(.12,0.,0.,0.))
 portrait.custom_aabb=AABB(Vector3(-.5,0.,-.3),Vector3(1.,2.,.6))
 var display:=MultiMeshInstance3D.new()
 display.multimesh=portrait
 display.material_override=surface
 view.add_child(display)
 var key:=DirectionalLight3D.new()
 key.rotation_degrees=Vector3(-32,149,0)
 key.light_color=Color("#fff4dd")
 key.light_energy=1.22
 view.add_child(key)
 var camera:=Camera3D.new()
 camera.position=Vector3(.16,1.65,-1.03)
 camera.fov=29.
 view.add_child(camera)
 camera.look_at(Vector3(0,1.64,0))
 camera.current=true
