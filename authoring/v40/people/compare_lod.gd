extends SceneTree
func _initialize():call_deferred("run")
func run():
 RenderingServer.set_render_loop_enabled(false)
 var setting=Environment.new();setting.background_mode=Environment.BG_COLOR;setting.background_color=Color("#d4d7da");setting.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;setting.ambient_light_color=Color("#fff2e2");setting.ambient_light_energy=.9
 var env=WorldEnvironment.new();env.environment=setting;root.add_child(env)
 var sun=DirectionalLight3D.new();sun.light_energy=1.25;root.add_child(sun);sun.rotation_degrees=Vector3(-42,-32,0)
 var cam=Camera3D.new();root.add_child(cam);cam.fov=31;cam.current=true;root.size=Vector2i(960,600)
 var docs=JSON.parse_string(FileAccess.get_file_as_string("res://source/v19/shoppers.json"))
 for id in ["V18-A-20","V18-A-19","V18-A-01"]:
  var row=docs.people.filter(func(d):return d.id==id)[0].duplicate()
  row.p=[0.,0.,0.];row.yaw=0.;row.erase("seat_body");row.browse_cycle=false
  var actor=load("res://shopper_actor_v20.gd").new();root.add_child(actor);
  var proxy:bool=OS.get_cmdline_user_args().size()>1 and OS.get_cmdline_user_args()[1]=="proxy"
  if actor.has_method("setup_streamed"):
   actor.setup_streamed(null,row,true)
   if not proxy:actor.install_detail()
  else:actor.setup(null,row)
  actor.frozen=true;actor.clock=1.7;actor.pose(1.7,false);actor.global_position=Vector3.ZERO
  for view in ["body","face"]:
   cam.global_position=Vector3(.36,1.1,-3.8)if view=="body"else Vector3(.19,1.62,-1.0)
   var h=1.54 if actor.studio_visual!=null or str(actor.studio_cut)!="" else 1.71*actor.visual.scale.y
   cam.look_at(Vector3(0,.94 if view=="body"else h,0))
   await process_frame;await process_frame;RenderingServer.force_draw(false)
   root.get_texture().get_image().save_jpg(OS.get_cmdline_user_args()[0]+"/"+id+"-"+view+".jpg",.90)
  actor.free()
 quit()
