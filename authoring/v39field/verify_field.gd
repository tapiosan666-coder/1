extends SceneTree
var g
var hunt
var kit
var out:String
var graphics:bool
var checks:Dictionary={}
var cat_results:Array=[]
var states:Array=[]
var errors:Array=[]
func put(tag:String,value:bool,details={}) -> void:
 checks[tag]={"pass":value,"observed":details}
 print("FIELD_CHECK ",tag," ",value," ",str(details).substr(0,155))
 if not value:errors.append(tag)
func _initialize()->void:
 out=OS.get_cmdline_user_args()[0];graphics=OS.get_cmdline_user_args().has("--photos");call_deferred("run")
func capture(tag:String)->void:
 if not graphics:return
 RenderingServer.set_render_loop_enabled(false)
 await process_frame
 RenderingServer.force_draw(false)
 var image:=root.get_texture().get_image()
 if image!=null and image.get_size()==Vector2i(1920,1080):image.save_jpg(out.path_join(tag+".jpg"),.91)
func button(key:Key)->void:
 var e:=InputEventKey.new();e.keycode=key;e.physical_keycode=key;e.pressed=true;Input.parse_input_event(e);await process_frame
 var u:=InputEventKey.new();u.keycode=key;u.physical_keycode=key;u.pressed=false;Input.parse_input_event(u);await process_frame
func wait_ticks(count:int)->void:
 for i in count:await physics_frame
func look(at:Vector3)->void:
 var p:CharacterBody3D=g.player;var delta:Vector3=at-p.camera.global_position
 p.rotation.y=atan2(-delta.x,-delta.z)
 p.camera.rotation.x=atan2(delta.y,Vector2(delta.x,delta.z).length());p.reset_physics_interpolation()
func show_cat(id:int)->void:
 var aim:Vector3=hunt.person_position(id)
 var p:CharacterBody3D=g.player
 for angle in range(8):
  var pos:=aim+Vector3(sin(angle*PI/4.)*2.6,0,cos(angle*PI/4.)*2.6)
  var supported:Vector3=kit.cat.floor_point(pos)
  if supported==Vector3.INF:continue
  if hunt.clear_sight(supported+Vector3.UP*1.55,aim+Vector3.UP):
   hunt.place_player(supported,0.,0.)
   await wait_ticks(6);look(aim+Vector3.UP*.8);return
func run()->void:
 DirAccess.make_dir_recursive_absolute(out)
 RenderingServer.set_render_loop_enabled(false)
 g=load("res://main.tscn").instantiate();root.add_child(g)
 while g.identity_game==null or g.field_kit==null:await process_frame
 await physics_frame
 hunt=g.identity_game;kit=g.field_kit
 hunt.enter_run(true,51904)
 await wait_ticks(12)
 hunt.scanned.connect(func(id:int,result:int,source:int):if source==2:cat_results.append([id,result]))
 var shape:Dictionary={}
 for row:Dictionary in kit.bag.chests:shape[row.rarity]=int(shape.get(row.rarity,0))+1
 put("new_run_chest_count_and_rarity",kit.cases.size()==10 and shape=={"通常":6,"レア":3,"伝説":1},shape)
 put("reader_in_camera",is_instance_valid(kit.reader) and kit.reader.get_parent()==g.player.camera and kit.reader.visible)
 # Skills are granted with test AP via the real shop for an isolated feature test.
 hunt.run.ap=30000
 for key in ["cat","cat_speed","cat_speed","cat_search","cat_extra","cat_extra","gun","cart","slide","air_dash","hook","double_jump"]:hunt.run.purchase(key)
 var origin:Vector3=g.player.position
 var cohort:Array=hunt.nearby(origin,12.)
 if not cohort.is_empty():
  var nearest:int=cohort[0]
  for a:int in cohort:
   if hunt.person_position(a).distance_to(origin)<hunt.person_position(nearest).distance_to(origin):nearest=a
  await show_cat(nearest)
  look(hunt.person_position(nearest)+Vector3.UP*.9)
  kit.cat.direct(nearest)
  for i in 1040:
   await physics_frame
   if i==140:await capture("field-cat")
   if not cat_results.is_empty() and i>=160:break
  var present:=0
  var active_targets:Array=[]
  for scout in kit.cats:
   if scout.visible:present+=1
   if scout.target>=0:active_targets.append(scout.target)
  put("deployed_cats",present==3,{"visible":present,"targets":active_targets})
  put("autonomous_special_scan",not cat_results.is_empty(),cat_results.duplicate())
 else:put("autonomous_special_scan",false,"no nearby person at entrance")
 hunt.equip(true);await wait_ticks(3)
 put("range_optics",kit.reader.visible and kit.optics.visible)
 hunt.equip(false)
 # Use the case's measured front, then press the public interaction key. Cases are in separate wings.
 var seen:=0
 for i in kit.bag.chests.size():
  var chest:Dictionary=kit.bag.chests[i];var at:Vector3=chest.pos
  var stand:=at
  for row:Dictionary in kit.stops:
   if at.distance_squared_to(g.v3(row.pos))<.001:stand=g.v3(row.stand);break
  hunt.place_player(stand,0.,0.)
  look(at+Vector3.UP*.35)
  await wait_ticks(20)
  if i==0:await capture("field-dispatch")
  await button(KEY_G)
  if kit.bag.chests[i].opened:seen+=1
 put("ten_cases_open_via_G",seen==10,seen)
 var bag_snapshot:Dictionary=kit.bag.inventory.duplicate()
 await button(KEY_I);put("pack_pause",g.ui.overlay=="pack" and not g.player.input_enabled)
 await button(KEY_ESCAPE)
 hunt.save_progress();var true_id:int=hunt.run.true_id
 hunt.leave_run();hunt.enter_run(false);await wait_ticks(4)
 put("cases_inventory_resume",kit.bag.inventory==bag_snapshot and kit.bag.chests.all(func(row):return row.opened) and hunt.run.true_id==true_id)
 kit.bag.inventory["clock"]=1;kit.use_item("clock");var pre:float=hunt.crowd.clock
 await wait_ticks(25)
 put("clock_stops_crowd",kit.freeze_active() and is_equal_approx(pre,hunt.crowd.clock),[pre,hunt.crowd.clock])
 kit.bag.inventory["cart"]=1;kit.use_item("cart");await wait_ticks(3)
 put("timed_cart_multiplier",is_equal_approx(g.player.hunt_cart_scale,1.7))
 # A direct Z input aimed at clear public floor follows a physical path on the same layer.
 hunt.place_player(origin,0.,0.);await wait_ticks(8)
 var hooked:=false
 for dir in [Vector3.FORWARD,Vector3.RIGHT,Vector3.LEFT,Vector3.BACK]:
  look(g.player.position+dir*7.)
  kit.mobility.cast_hook()
  if kit.mobility.tow!=Vector3.INF:
   var start:Vector3=g.player.position
   await wait_ticks(75)
   hooked=start.distance_to(g.player.position)>2. and absf(start.y-g.player.position.y)<.35 and g.player.is_on_floor()
   break
 put("floor_hook_physical",hooked)
 hunt.leave_run();await wait_ticks(2)
 put("free_exploration_after_return",not kit.reader.visible and not kit.cat.visible and not g.player.hunt_jump_enabled)
 var f:=FileAccess.open(out.path_join("results.json"),FileAccess.WRITE)
 f.store_string(JSON.stringify({"checks":checks,"failed":errors,"human_operation":false,"method":"Godot physics loop, real keyboard G/I/Escape and API triggers, test AP for unlocks"}, " "));f.close()
 g.queue_free();await process_frame;quit(0 if errors.is_empty() else 1)
