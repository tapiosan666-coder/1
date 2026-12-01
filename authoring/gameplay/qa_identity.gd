extends SceneTree
const Rules=preload("res://gameplay_v39_rules.gd")
var mode
var game
var checks:Array=[]
var target:=-1
var output:String
func _initialize()->void:call_deferred("run")
func check(title:String,value:bool,detail:Variant=null)->void:
 checks.append({"check":title,"pass":value,"detail":detail});print("IDENTITY_CHECK ",title," ",value," ",detail)
func key(code:int)->void:
 var event:=InputEventKey.new();event.keycode=code;event.physical_keycode=code;event.pressed=true;Input.parse_input_event(event)
 await process_frame;event=event.duplicate();event.pressed=false;Input.parse_input_event(event);await process_frame
func button(pressed:bool)->void:
 var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.pressed=pressed;Input.parse_input_event(e);await process_frame
func frame_person(id:int)->bool:
 var centre:Vector3=mode.person_position(id);var stream=game.get_node("V30_Runtime")
 mode.place_player(centre,0.,0.);stream.prepare_position(game.player.position)
 for i in 3:await physics_frame
 var state:PhysicsDirectSpaceState3D=game.player.get_world_3d().direct_space_state;var box:=PhysicsShapeQueryParameters3D.new();var capsule:=CapsuleShape3D.new();capsule.height=1.82;capsule.radius=.31;box.shape=capsule;box.collision_mask=1;box.exclude=[game.player.get_rid()]
 for r:float in [2.7,2.,1.35,3.3,1.0]:
  for q in 16:
   var origin:Vector3=centre+Vector3(sin(q*TAU/16.),0,cos(q*TAU/16.))*r
   var floor_hit=state.intersect_ray(PhysicsRayQueryParameters3D.create(origin+Vector3.UP*.35,origin-Vector3.UP*.36,1,[game.player.get_rid()]))
   if floor_hit.is_empty() or floor_hit.normal.y<.97:continue
   origin.y=floor_hit.position.y;box.transform=Transform3D(Basis.IDENTITY,origin+Vector3.UP*.94)
   if not state.intersect_shape(box,1).is_empty():continue
   var target_point:Vector3=mode.person_position(id)+Vector3.UP*1.18
   if not mode.clear_sight(origin+Vector3.UP*1.68,target_point):continue
   var aim:Vector3=target_point-origin-Vector3.UP*1.68
   mode.place_player(origin,atan2(-aim.x,-aim.z),atan2(aim.y,Vector2(aim.x,aim.z).length()))
   if mode.aim_id(6.)==id:
    for i in 3:await physics_frame
    return mode.aim_id(6.)==id
 return false
func capture(name:String)->void:
 if not OS.get_cmdline_user_args().has("pictures"):return
 print("IDENTITY_CAPTURE begin ",name)
 RenderingServer.set_render_loop_enabled(true)
 for i in 2:
  await process_frame;await RenderingServer.frame_post_draw
 print("IDENTITY_CAPTURE GPU ",name)
 var img:=root.get_texture().get_image();img.save_jpg(output.path_join(name+".jpg"),.91)
 RenderingServer.set_render_loop_enabled(false)
func check_obstruction(id:int)->void:
 var eye:Vector3=game.player.camera.global_position
 var target_point:Vector3=mode.person_position(id)+Vector3.UP*1.18
 var wall:=StaticBody3D.new()
 var shape:=CollisionShape3D.new()
 var panel:=BoxShape3D.new();panel.size=Vector3(1.3,1.85,.15)
 shape.shape=panel;wall.add_child(shape);game.add_child(wall)
 wall.position=(eye+target_point)*.5
 wall.look_at(Vector3(target_point.x,wall.position.y,target_point.z))
 await physics_frame;await physics_frame
 check("front wall blocks a valid body target",mode.aim_id(6.)!=id)
 wall.queue_free();await physics_frame;await physics_frame
 check("line of sight restores when the obstruction is removed",mode.aim_id(6.)==id)
func run()->void:
 output=OS.get_cmdline_user_args()[0];DirAccess.make_dir_recursive_absolute(output)
 RenderingServer.set_render_loop_enabled(false);game=load("res://main.tscn").instantiate();root.add_child(game)
 while game.results.is_empty():await process_frame
 for i in 3:await process_frame
 if game.identity_game==null:
  if not OS.get_cmdline_user_args().has("isolated"):
   push_error("Identity game missing from normal entry");quit(2);return
  game.identity_game=preload("res://gameplay_v39.gd").new();game.add_child(game.identity_game);game.identity_game.setup(game)
 mode=game.identity_game
 mode.store=load("res://gameplay_v39_save.gd").new(output+"/round");mode.pending={}
 await key(KEY_J);check("journal reached from mall by J",game.ui.overlay=="identity")
 await capture("01-journal")
 mode.enter_run(true,361);target=mode.run.true_id;var initial_seed=target
 var walking:=0
 for id in 5000:
  if mode.crowd.tracks[id].length()>.1:walking+=1
 check("prescribed population and 15 areas",mode.crowd.homes.size()==5000 and mode.crowd.areas.size()==15,walking)
 mode.snapshot(0.,6.)
 mode.journal.update_hud()
 var radar=mode.journal.radar
 var revision:int=radar.cached_revision
 var first_size:int=mode.snap_points.size()
 mode.journal.radar_floor=2;mode.journal.update_hud()
 check("city sonar retains 5,000 fixed points and changes dial cache with floor",first_size==5000 and radar.cached_revision==revision and radar.cached_floor==2)
 mode.snapshot(15.,4.);mode.journal.update_hud()
 check("local snapshot refreshes captured points and HUD",radar.cached_revision==revision+1 and mode.snap_points.size()<5000 and mode.snap_radius==15.)
 mode.snap_left=0.;mode.journal.update_hud()
 var data:Dictionary=mode.layout.areas["A-1F"];var fake:int=data.start
 while fake==target or mode.crowd.rows[fake][6]==1:fake+=1
 var framed:bool=await frame_person(fake);check("physical floor plus camera aim",framed,{"id":fake,"mouse":Input.mouse_mode})
 if framed:
  mode.crowd.near_ids=mode.crowd.seek_area(game.player.position,62.)
  mode.crowd.render_near(game.player.position)
  var visible_batches:Array=[]
  for batch:MultiMesh in mode.crowd.batches:visible_batches.append(batch.visible_instance_count)
  var f=FileAccess.open(output.path_join("camera-batches.json"),FileAccess.WRITE)
  f.store_string(JSON.stringify({"map":"A-1F","simulated_id":fake,"camera":str(game.player.camera.global_position),"within_15m":visible_batches[0],"LOD_15_to_38m":visible_batches[1],"LOD_38_to_62m":visible_batches[4],"satchels":visible_batches[2],"carriers":visible_batches[3],"method":"Culled MultiMesh submissions for the scan test camera, inspected in the live engine. This is not a GPU draw-call counter."}," "));f.close()
  await check_obstruction(fake)
 await capture("02-identity")
 await button(true)
 for i in 31:await physics_frame
 var charge:float=mode.charge_ratio;await button(false);await physics_frame
 check("interrupted handheld clears partial progress",charge>.04 and mode.charge_ratio==0 and mode.run.cleared==0,charge)
 await button(true)
 for i in 130:await physics_frame
 await button(false);check("actual 2s handheld rejects decoy once and awards 10 AP",mode.run.eliminated[fake]==1 and mode.run.ap==10,mode.run.cleared)
 mode.resolve(fake,0);check("repeat cannot earn AP twice",mode.run.ap==10)
 var before:int=mode.run.cleared
 for id in 7:
  if id!=target:mode.resolve(id,Rules.Source.SPECIAL)
 var saved_ap:int=mode.run.ap;mode.unlock("handheld_speed");check("AP upgrade charges original price",mode.run.upgrades.handheld_speed==1 and mode.run.ap==saved_ap-60)
 mode.save_progress();mode.leave_run();check("free exploration preserves records",not mode.active and mode.pending.true_id==target)
 # Reopen the last disk generation through the same entry used after restarting from the frontend.
 mode.pending=mode.store.latest();mode.enter_run(false)
 var stream=game.get_node("V30_Runtime")
 var deadline:=Time.get_ticks_msec()+180000
 while stream.is_traveling() and Time.get_ticks_msec()<deadline:await process_frame
 check("reload restores fixed target, AP, prior eliminations and equipment",mode.run.true_id==target and mode.run.eliminated[fake]==1 and mode.run.upgrades.handheld_speed==1)
 mode.resolve(target,Rules.Source.SPECIAL);check("special locates without winning",mode.run.located and not mode.run.won)
 framed=await frame_person(target);check("true target reachable for test",framed,target)
 if framed:
  await button(true)
  for i in 104:await physics_frame
  await button(false)
 check("handheld final confirmation completes the run",mode.run.won and game.ui.overlay=="identity" and mode.journal.page=="result",mode.charge_ratio)
 await capture("03-found")
 await key(KEY_ENTER);check("ending returns to exploration",not mode.active and game.player.input_enabled)
 var save=mode.store.latest();check("completion survived disk roundtrip",save.get("won",false) and int(save.true_id)==initial_seed)
 var no_decoy=Rules.new(5000,361);check("genuine first person can win immediately",no_decoy.scan(no_decoy.true_id,Rules.Source.HANDHELD)==Rules.Result.FOUND and no_decoy.cleared==0)
 var funded=Rules.new(5000,361)
 funded.ap=30000
 check("locked gun branch prevents spread purchase",not funded.purchase("burst"))
 var cost:int=funded.price("gun")
 check("gun unlock at population-adjusted price",funded.purchase("gun") and funded.ap==30000-cost,cost)
 var id:int=0 if funded.true_id!=0 else 1
 var correct_hits:=true
 for i in 4:correct_hits=correct_hits and funded.scan(id,Rules.Source.GUN)==Rules.Result.HIT
 check("base gun resolves a decoy after five hits",correct_hits and funded.scan(id,Rules.Source.GUN)==Rules.Result.FAKE)
 check("unvisited station blocked after travel upgrade",funded.purchase("travel") and not funded.can_travel("C-RF"))
 funded.visited["C-RF"]=true
 check("visited station unlocked after travel upgrade",funded.can_travel("C-RF"))
 var ok:=true
 for item in checks:ok=ok and item["pass"]
 var file=FileAccess.open(output+"/identity-checks.json",FileAccess.WRITE);file.store_string(JSON.stringify({"pass":ok,"rows":checks,"actual_human":false}, " "));file.close()
 game.queue_free();await process_frame;quit(0 if ok else 1)
