extends SceneTree
## Compare a real rendered ID to its gameplay target at three LODs, including after the lane reverses.
class Walker extends Node3D:
 var camera:=Camera3D.new()
class Hall extends Node3D:
 var player:=Walker.new()
 var field_kit=null
 func read_json(path:String):return JSON.parse_string(FileAccess.get_file_as_string(path))
class Hunt extends RefCounted:
 var game
 var active:=true
 var run
 func active_play()->bool:return true
func _initialize()->void:call_deferred("run")
func run()->void:
 var out:String=OS.get_cmdline_user_args()[0]
 DirAccess.make_dir_recursive_absolute(out)
 root.size=Vector2i(768,432)
 var hall:=Hall.new();root.add_child(hall);hall.add_child(hall.player);hall.player.add_child(hall.player.camera)
 var cam:=hall.player.camera
 var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color(0.,0.,0.);env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color.WHITE;env.ambient_light_energy=1.
 cam.environment=env;cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=5.0;cam.current=true
 var light:=DirectionalLight3D.new();hall.add_child(light);light.rotation=Vector3(-1.,-.5,0.);light.light_energy=.6
 var mode:=Hunt.new();mode.game=hall;mode.run=load("res://gameplay_v39_rules.gd").new(5000,361)
 var crowd=load("res://gameplay_v39_crowd.gd").new();hall.add_child(crowd)
 crowd.setup(mode,hall.read_json("res://source/gameplay/identity-sites.json"));crowd.set_process(false)
 var who:=4124
 var origin:Vector3=crowd.homes[who];var path:Vector3=crowd.tracks[who]
 assert(path.x>5.5)
 var expected:Array=[]
 var travel:float=path.length()/(.86+float(who%9)*.035)
 var cycle:=2.*(travel+1.4+float(who%6)*.42)
 var phase:=fposmod(float(who%103)*.431,cycle)
 for depth:float in [9.,22.,45.]:
  hall.player.position=origin+.5*path+Vector3(0.,.94,depth)
  hall.player.reset_physics_interpolation();hall.player.force_update_transform();cam.force_update_transform()
  for fraction:float in [.05,.35,.6,.9]:
   crowd.clock=cycle*(2.+fraction)-phase
   for mat in [crowd.material,crowd.distance_material,crowd.distant_material]:
    mat.set_shader_parameter("motion_clock",crowd.clock)
   crowd.near_ids.assign([who]);crowd.render_near(hall.player.position)
   for t in 3:
    await process_frame;await RenderingServer.frame_post_draw
   var image:=root.get_texture().get_image();var key:="%02d-%.2f"%[int(depth),fraction]
   image.save_png(out.path_join(key+".png"))
   var pos:Vector3=crowd.position_of(who)
   var xy:=cam.unproject_position(pos)
   expected.append({"view":key,"depth_m":depth,"cpu_target_pixel":[xy.x,xy.y],"phase_fraction":fraction,"pixel_per_meter":root.size.y/cam.size,"ids":str(crowd.previous),"rendered":image.get_size().x})
 var f:=FileAccess.open(out.path_join("analytic.json"),FileAccess.WRITE);f.store_string(JSON.stringify(expected," "));f.close();hall.free();quit()
