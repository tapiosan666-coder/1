extends SceneTree
## Isolate one real GPU-driven shopper under repeatable light, using the actual hunt materials and geometry.
class Walker extends Node3D:
 var camera:=Camera3D.new()
class Hall extends Node3D:
 var player:=Walker.new()
 func read_json(path:String):return JSON.parse_string(FileAccess.get_file_as_string(path))
class Hunt extends RefCounted:
 var game
 var run
 var active:=true
 func active_play()->bool:return true
func _initialize()->void:call_deferred("capture")
func capture()->void:
 var args:=OS.get_cmdline_user_args()
 root.size=Vector2i(960,640)
 var hall:=Hall.new();root.add_child(hall);hall.add_child(hall.player);hall.player.add_child(hall.player.camera)
 var camera:=hall.player.camera;camera.current=true;camera.fov=36
 var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("#98ada7");env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_energy=.82;env.ambient_light_color=Color("#e3edff");camera.environment=env
 var light:=DirectionalLight3D.new();hall.add_child(light);light.rotation=Vector3(-.6,-2.4,0.);light.light_energy=1.24
 var fill:=DirectionalLight3D.new();hall.add_child(fill);fill.rotation=Vector3(-.2,.8,0.);fill.light_color=Color("#ffe2a8");fill.light_energy=.55
 var mode:=Hunt.new();mode.game=hall;mode.run=load("res://gameplay_v39_rules.gd").new(5000,361)
 var crowd=load("res://gameplay_v39_crowd.gd").new();hall.add_child(crowd);crowd.setup(mode,hall.read_json("res://source/gameplay/identity-sites.json"));crowd.set_process(false)
 var mm:MultiMesh=crowd.batches[0]
 mm.visible_instance_count=1;mm.set_instance_transform(0,Transform3D.IDENTITY);mm.set_instance_custom_data(0,Color(14.,0.,0.,1.));mm.custom_aabb=AABB(Vector3(-1.,-.1,-1.),Vector3(2.,2.4,2.))
 var setups:=[["portrait",Vector3(-.18,1.67,-.69),Vector3(0,1.68,-.025)],["figure",Vector3(-.65,1.36,-3.09),Vector3(0,.91,0)]]
 for entry in setups:
  camera.global_position=entry[1];camera.look_at(entry[2])
  for i in 4:await process_frame;await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_jpg(args[0]+"/"+args[1]+"-"+entry[0]+".jpg",.95)
 for sample in [0.10,0.36,0.61]:
  mm.set_instance_custom_data(0,Color(14.,1.,sample,1.))
  camera.global_position=Vector3(-2.50,1.10,-1.80);camera.look_at(Vector3(0,.90,0.))
  for i in 3:await process_frame;await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_jpg(args[0]+"/"+args[1]+"-step-"+str(sample)+".jpg",.94)
 hall.free();quit()
