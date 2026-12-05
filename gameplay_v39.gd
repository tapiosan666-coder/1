extends Node
signal run_started
signal run_restored
signal returned_to_explore
signal scanned(id:int,result:int,source:int)
const Rules=preload("res://gameplay_v39_rules.gd")
const Store=preload("res://gameplay_v39_save.gd")
const Crowd=preload("res://gameplay_v39_crowd.gd")
const Journal=preload("res://gameplay_v39_ui.gd")
const LAYOUT="res://source/gameplay/identity-sites.json"
var game
var run
var crowd
var journal
var store
var layout:Dictionary={}
var extras:Dictionary={}
var pending:Dictionary={}
var active:=false
var appearance:Dictionary={"skin":0,"hair":0,"width":1}
var gun_equipped:=false
var charge_ratio:=0.
var combo:=0
var combo_left:=0.
var ammo:=30
var elapsed:=0.
var gun_delay:=0.
var technique_delays:Dictionary={}
var next_auto_save:=false
var reload_left:=0.
var sonar_left:=0.
var pulse_left:=0.
var chain_left:=0.
var aim_target:=-1
var lock_id:=-1
var lock_seconds:=0.
var held:=false
var notice:=""
var notice_left:=0.
var timeline:=0.
var save_tick:=0.
var visit_tick:=0.
var save_point:=[]
var snapshot_revision:=0
var snap_points:=PackedVector3Array()
var snap_left:=0.
var snap_radius:=0.
var snap_center:=Vector3.ZERO
var discovered_area:=""
var reticle_tick:=0.
var ready_game:=false
var suppress_saves:=false
func setup(scene,save_folder:String="user://identity-v39")->void:
 game=scene;name="IdentityGame";store=Store.new(save_folder);pending=store.latest()
 if not pending.is_empty():appearance=pending.get("appearance",appearance).duplicate()
 journal=Journal.new();add_child(journal);journal.setup(self);ready_game=true
func load_layout()->bool:
 if layout.is_empty():
  layout=game.read_json(LAYOUT)
  if layout.get("records",[]).size()!=Rules.FULL_POPULATION:
   status("探索データを読み込めません。");return false
 if crowd==null:
  crowd=Crowd.new();add_child(crowd);crowd.setup(self,layout)
 return true
func enter_run(fresh:bool=false,seed_value:int=-1)->bool:
 if not load_layout():return false
 active=true;crowd.visible=true;crowd.reset();update_appearance();held=false;clear_lock();gun_equipped=false
 snap_points.clear();snap_left=0.;save_tick=0.;visit_tick=0.;discovered_area="";combo=0;combo_left=0.
 if not fresh and not pending.is_empty():
  var d:=pending;run=Rules.new(5000,0);run.true_id=int(d.true_id)
  for key in run.upgrades:run.upgrades[key]=clampi(int(d.get("upgrades",{}).get(key,0)),0,int(Rules.SKILLS[key].max))
  for index in d.get("eliminated",[]):
   var id:=int(index)
   if id>=0 and id<5000 and id!=run.true_id and not run.eliminated[id]:run.eliminated[id]=1;run.cleared+=1
  for key in d.get("hits",{}):
   var id:=int(key)
   if id>=0 and id<5000:run.hits[id]=clampi(int(d.hits[key]),0,5)
  run.won=d.get("won",false);run.located=d.get("located",false) or run.won
  run.ap=maxi(0,d.get("ap",0));run.visited=d.get("visited",{}).duplicate()
  elapsed=float(d.get("elapsed",0.));crowd.clock=float(d.get("world_clock",elapsed));ammo=clampi(d.get("ammo",30),0,run.magazine_size())
  technique_delays=d.get("techniques",{}).duplicate();gun_equipped=d.get("gun",false) and run.upgrades.gun>0;extras=d.get("extras",{}).duplicate(true)
  var cds:Array=d.get("timers",[0.,0.,0.,0.]);reload_left=cds[0];sonar_left=cds[1];pulse_left=cds[2];chain_left=cds[3]
  save_point=d.get("place",[]);journal.close()
  if save_point.size()==5:request_player_location(Vector3(save_point[0],save_point[1],save_point[2]),save_point[3],save_point[4],"再開地点")
  run_restored.emit()
 else:
  technique_delays={};run=Rules.new(Rules.FULL_POPULATION,seed_value);elapsed=0.;extras={};reload_left=0.;sonar_left=0.;pulse_left=0.;chain_left=0.;gun_delay=0.;ammo=run.magazine_size()
  save_point=[];journal.close();run_started.emit();save_progress()
 if run.won:journal.open("result")
 else:status("同じ顔の人を見つけ、照準を合わせて左ボタンを長押し。")
 return true
func active_play()->bool:
 if not active or run==null or run.won or game.ui==null or game.ui.overlay!="" or not game.player.input_enabled:return false
 var stream=game.get_node_or_null("V30_Runtime");return stream==null or not stream.is_traveling()
func request_player_location(p:Vector3,yaw:float,pitch:float,label:String)->bool:
 var stream=game.get_node_or_null("V30_Runtime")
 if stream and stream.has_method("request_location"):
  return stream.request_location(p,yaw,pitch,label)
 place_player(p,yaw,pitch)
 return true
func place_player(p:Vector3,yaw:float,pitch:float)->void:
 var stream=game.get_node_or_null("V30_Runtime");game.player.position=p+Vector3.UP*.055
 game.player.rotation.y=yaw;game.player.camera.rotation.x=pitch
 game.player.reset_motion_state()
 if stream:stream.prepare_position(game.player.position)
 game.player.reset_physics_interpolation()
func leave_run()->void:
 if not active:return
 save_progress();active=false;held=false;clear_lock();snap_left=0.;crowd.hide();journal.close();returned_to_explore.emit()
func clear_lock()->void:
 lock_id=-1;lock_seconds=0.;charge_ratio=0.
func status(message:String)->void:notice=message;notice_left=4.0
func nearby(origin:Vector3,radius:float,include_cleared:bool=false)->Array[int]:
 var found:Array[int]=[]
 if not active or not crowd:return found
 for id:int in crowd.seek_area(origin,radius):
  if (include_cleared or not run.eliminated[id]) and person_position(id).distance_squared_to(origin)<=radius*radius:found.append(id)
 return found
func person_position(id:int)->Vector3:return crowd.position_of(id) if crowd else Vector3.INF
func clear_sight(start:Vector3,end:Vector3)->bool:
 if start.distance_squared_to(end)<.0001:return true
 var q:=PhysicsRayQueryParameters3D.create(start,end,1,[game.player.get_rid()])
 return game.player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func aim_list(distance:float)->Array[int]:
 var choices:Array=[]
 var camera:Camera3D=game.player.camera;var eye:=camera.global_position;var fwd:Vector3=-camera.global_basis.z
 if not active or not crowd:return []
 var radius:=distance+1.
 for id:int in crowd.seek_area(eye,radius):
  if run.eliminated[id]:continue
  var start:=person_position(id)
  if start.distance_squared_to(eye)>radius*radius:continue
  var breast:=start+Vector3.UP*1.08;var along:float=(breast-eye).dot(fwd)
  if along<.08:continue
  var projected:=eye+fwd*along;var center:=start+Vector3.UP*clampf(projected.y-start.y,.32,1.61)
  along=(center-eye).dot(fwd)
  if along<.08 or along>distance or (eye+fwd*along).distance_squared_to(center)>.44*.44:continue
  choices.append([along,id,center])
 choices.sort_custom(func(a,b):return a[0]<b[0])
 var ids:Array[int]=[]
 for row in choices:
  if clear_sight(eye,row[2]):ids.append(row[1])
 return ids
func aim_id(distance:float)->int:
 var hits=aim_list(distance);return -1 if hits.is_empty() else hits[0]
func resolve(id:int,source:int)->int:
 if not active or not run:return Rules.Result.INVALID
 var result:int=run.scan(id,source)
 if result==Rules.Result.HIT:
  status("スキャン命中　%d / %d"%[run.hits[id],run.required_hits()])
 elif result==Rules.Result.FAKE:
  combo+=1
  combo_left=3.
  crowd.on_resolved(id)
  status("反応なし　＋10 AP" + ("　%d コンボ"%combo if combo>1 else ""))
 elif result==Rules.Result.LOCATED:
  status("本物の反応。1で手持ちスキャナーに切り替えて最終確認。")
 elif result==Rules.Result.FOUND:
  held=false;clear_lock();status("本当の自分を見つけた");journal.open("result")
 scanned.emit(id,result,source)
 if not suppress_saves:
  if result in [Rules.Result.FOUND,Rules.Result.LOCATED]:save_progress()
  elif result==Rules.Result.FAKE:next_auto_save=true
 return result
func tick_handheld(dt:float,id:int,pressed:bool)->void:
 if not pressed or id<0:
  clear_lock();return
 if lock_id!=id:
  lock_id=id;lock_seconds=0.
 lock_seconds+=dt;charge_ratio=clampf(lock_seconds/run.handheld_seconds(),0.,1.)
 if charge_ratio>=1.-.00001:
  resolve(id,Rules.Source.HANDHELD);clear_lock()
func shoot()->void:
 if gun_delay>0. or reload_left>0.:return
 if ammo==0:start_reload();return
 gun_delay=.16-.022*run.upgrades.trigger;ammo-=1
 var targets:=aim_list(run.scan_range())
 for i in mini(3 if run.upgrades.pierce>0 else 1,targets.size()):resolve(targets[i],Rules.Source.GUN)
 if ammo==0:start_reload()
func start_reload()->void:
 if gun_equipped and ammo<run.magazine_size() and reload_left<=0:reload_left=run.reload_seconds()
func equip(gun:bool)->void:
 if gun and run.upgrades.gun<1:status("スキャン銃は J のスキルから解放できます。");return
 gun_equipped=gun;clear_lock()
func unlock(key:String)->void:
 if not active or not run or run.won:return
 var cost:int=run.price(key)
 if run.purchase(key):
  if key=="gun":equip(true);ammo=run.magazine_size()
  save_progress();status("%sを取得　−%d AP"%[Rules.SKILLS[key].name,cost])
 else:status(run.purchase_reason(key))
 journal.refresh()
func special_chain()->void:
 if run.upgrades.chain<1:status("連鎖スキャンはJのスキルから解放できます。");return
 if chain_left>0.:return
 var id:=aim_id(30.)
 if id<0:status("連鎖の起点にする人物に照準を合わせてください。");return
 var visited:Dictionary={};chain_left=20.;suppress_saves=true
 for i in 8:
  visited[id]=true;var start:=person_position(id)+Vector3.UP;resolve(id,Rules.Source.SPECIAL)
  var next:=-1;var best:=26.
  for candidate:int in nearby(start-Vector3.UP,5.):
   var end:=person_position(candidate)+Vector3.UP;var d:=start.distance_squared_to(end)
   if not visited.has(candidate) and d<best and clear_sight(start,end):next=candidate;best=d
  if next<0:break
  id=next
 suppress_saves=false;save_progress()
func area_pulse()->void:
 if run.upgrades.pulse<1:status("範囲スキャンはJのスキルから解放できます。");return
 if pulse_left>0.:return
 pulse_left=25.;suppress_saves=true
 for id:int in nearby(game.player.position,4.+4.*run.upgrades.pulse):resolve(id,Rules.Source.SPECIAL)
 suppress_saves=false;save_progress()
func attract_near(center:Vector3,secs:float)->void:
 if crowd and active:crowd.attract(center,secs)
func reveal_all(seconds:float)->void:
 snapshot(0.,seconds)
func snapshot(radius:float,seconds:float)->void:
 if not active:return
 snap_points.clear();snap_center=game.player.position;snap_radius=radius;snap_left=seconds;snapshot_revision+=1
 if radius>0.:
  for id:int in nearby(snap_center,radius):snap_points.append(person_position(id))
 else:
  for id in run.population:
   if not run.eliminated[id]:snap_points.append(person_position(id))
 journal.radar_floor=clampi(roundi(game.player.position.y/5.45),-1,3)
 status("ソナーに%d人を記録"%snap_points.size())
func sonar()->void:
 var level:int=run.upgrades.sonar
 if level==0:status("ソナーはJのスキルから解放できます。");return
 if sonar_left>0.:return
 sonar_left=12.;snapshot([15.,30.,50.,80.,120.][level-1],4.)
func visit()->void:
 for way:Dictionary in layout.destinations:
  if game.player.position.distance_squared_to(game.v3(way.p))>9.:continue
  var tag:String=way.wing+"-"+way.floor
  if not run.visited.has(tag):run.visited[tag]=true;status("%s館 %s　案内地点を記録"%[way.wing,way.floor]);save_progress()
func travel(tag:String)->void:
 if not active or run.won or not run.can_travel(tag):
  status("この地点へは、移動スキルと案内地点の訪問が必要です。");return
 for way in layout.destinations:
  if tag!=way.wing+"-"+way.floor:continue
  var label:="%s館 %s　%s 前"%[way.wing,way.floor,way.store]
  journal.close();game.ui.close()
  if request_player_location(game.v3(way.p),game.player.rotation.y,0.,label):status(label)
  return
func save_progress()->void:
 if not active or not run or suppress_saves:return
 var motion=game.get_node_or_null("V30_Runtime")
 if (motion==null or not motion.is_traveling()) and game.player.is_on_floor() and game.player.belt_id.is_empty() and game.player.position.is_finite():
  var p:Vector3=game.player.position;save_point=[p.x,p.y,p.z,game.player.rotation.y,game.player.camera.rotation.x]
 if game.get("field_kit") and game.field_kit.has_method("flush_state"):game.field_kit.flush_state()
 var gone:Array=[];var partial:Dictionary={}
 for id in run.population:
  if run.eliminated[id]:gone.append(id)
  elif run.hits[id]>0:partial[str(id)]=run.hits[id]
 pending={"schema":1,"appearance":appearance.duplicate(),"population":run.population,"true_id":run.true_id,"eliminated":gone,"hits":partial,"upgrades":run.upgrades.duplicate(),"ap":run.ap,"won":run.won,"located":run.located,"visited":run.visited.duplicate(),"elapsed":elapsed,"world_clock":crowd.clock,"ammo":ammo,"gun":gun_equipped,"techniques":technique_delays.duplicate(),"timers":[reload_left,sonar_left,pulse_left,chain_left],"place":save_point.duplicate(),"extras":extras.duplicate(true)}
 if not store.write(pending):status("進行を保存できませんでした。保存先の空き容量を確認してください。")
func _notification(what:int)->void:
 if what==NOTIFICATION_WM_CLOSE_REQUEST or what==NOTIFICATION_APPLICATION_FOCUS_OUT:
  held=false;clear_lock()
  if ready_game and is_instance_valid(game.player) and is_instance_valid(crowd):save_progress()
func _physics_process(dt:float)->void:
 if not ready_game:return
 if not active_play():held=false;clear_lock();return
 if next_auto_save:
  next_auto_save=false;save_progress()
 combo_left=maxf(0.,combo_left-dt)
 if combo_left==0.:combo=0
 for k in technique_delays:technique_delays[k]=maxf(0.,float(technique_delays[k])-dt)
 elapsed+=dt;timeline+=dt;notice_left=maxf(0.,notice_left-dt)
 snap_left=maxf(0.,snap_left-dt);gun_delay=maxf(0.,gun_delay-dt);sonar_left=maxf(0.,sonar_left-dt)
 chain_left=maxf(0.,chain_left-dt);pulse_left=maxf(0.,pulse_left-dt)
 if reload_left>0.:
  reload_left-=dt
  if reload_left<=0:ammo=run.magazine_size()
 reticle_tick-=dt
 if reticle_tick<=0. or held:
  reticle_tick=.12;aim_target=aim_id(run.scan_range() if gun_equipped else Rules.HANDHELD_RANGE)
 if gun_equipped:
  if held:shoot()
 else:tick_handheld(dt,aim_target,held)
 visit_tick+=dt
 if visit_tick>1.0:visit_tick=0.;visit()
 save_tick+=dt
 if save_tick>=20.:save_tick=0.;save_progress()
func _input(e:InputEvent)->void:
 if not ready_game:return
 if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_RIGHT and e.pressed and active_play() and gun_equipped:
  burst();get_viewport().set_input_as_handled();return
 if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
  if not e.pressed:held=false;clear_lock()
  elif active_play() and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:held=true
  return
 if not e is InputEventKey or not e.pressed or e.echo:return
 if game.ui.overlay=="identity":
  if journal.handle_key(e.keycode):get_viewport().set_input_as_handled()
  return
 if not game.ui.overlay.is_empty() or not game.player.input_enabled:return
 var transport=game.get_node_or_null("V30_Runtime")
 if transport and transport.is_traveling():return
 if e.keycode==KEY_J or (active and e.keycode==KEY_TAB):
  clear_lock();held=false;journal.open("skills" if e.keycode==KEY_TAB else "overview");get_viewport().set_input_as_handled();return
 if not active_play():return
 match e.keycode:
  KEY_1:equip(false)
  KEY_2:equip(true)
  KEY_3:technique("beam")
  KEY_4:technique("wave")
  KEY_5:technique("gravity")
  KEY_6:technique("wide")
  KEY_R:start_reload()
  KEY_Q:sonar()
  KEY_V:area_pulse()
  KEY_E:special_chain()
  KEY_BRACKETLEFT:journal.radar_floor=maxi(-1,journal.radar_floor-1)
  KEY_BRACKETRIGHT:journal.radar_floor=mini(3,journal.radar_floor+1)
  KEY_F1,KEY_F2,KEY_F3:journal.open("travel");status("実際に訪れた案内地点を選んで移動できます。")
  _:return
 get_viewport().set_input_as_handled()

func update_appearance()->void:
 if not crowd:return
 var skin_index:=clampi(int(appearance.get("skin",0)),0,2)
 var hair_index:=clampi(int(appearance.get("hair",0)),0,2)
 var width_index:=clampi(int(appearance.get("width",1)),0,2)
 if crowd.cast_target_material:
  crowd.cast_target_material.set_shader_parameter("skin_tone",[Color.WHITE,Color("cea382"),Color("ffddd2")][skin_index])
  crowd.cast_target_material.set_shader_parameter("hair_tone",[Color("ada7a5"),Color("cdaf9a"),Color("ffe3bc")][hair_index])
  crowd.cast_target_material.set_shader_parameter("face_width",[.93,1.,1.08][width_index])
 for mat:ShaderMaterial in [crowd.material,crowd.distance_material,crowd.distant_material]:
  mat.set_shader_parameter("skin_tone",[Color("c9a48e"),Color("ad8063"),Color("e1bdac")][skin_index])
  mat.set_shader_parameter("hair_tone",[Color("3b302f"),Color("543b32"),Color("795746")][hair_index])
  mat.set_shader_parameter("face_width",[.93,1.,1.08][width_index])
func _exit_tree()->void:
 if active and is_instance_valid(game) and is_instance_valid(game.player) and is_instance_valid(crowd):
  save_progress()

func frontal(length:float,spread:float,taper:float,cap:int)->Array[int]:
 var camera:Camera3D=game.player.camera;var origin:=camera.global_position;var direction:Vector3=-camera.global_basis.z
 var ranked:Array=[]
 for id:int in nearby(game.player.position,length+1.):
  var chest:=person_position(id)+Vector3.UP*1.1
  var z:float=direction.dot(chest-origin)
  if z<=0 or z>length:continue
  var lateral:float=chest.distance_to(origin+direction*z)
  if lateral>spread+z*taper or not clear_sight(origin,chest):continue
  ranked.append([z+.5*lateral,id])
 ranked.sort_custom(func(a,b):return a[0]<b[0])
 var output:Array[int]=[]
 for i in mini(cap,ranked.size()):output.append(ranked[i][1])
 return output
func burst()->void:
 if not gun_equipped or not run.upgrades.burst:
  status("拡散スキャンはスキルから解放できます。");return
 if gun_delay>0. or reload_left>0.:return
 if ammo<3:start_reload();return
 ammo-=3;gun_delay=.75
 var ids:=frontal(minf(26.,run.scan_range()),.5,.17,5)
 for id in ids:resolve(id,Rules.Source.GUN)
 status("拡散照射　%d人"%ids.size())
func technique(key:String)->void:
 if run.upgrades[key]<1:status("%sはスキルから解放できます。"%Rules.SKILLS[key].name);return
 var left:float=technique_delays.get(key,0.)
 if left>0.:status("再使用まで%d秒"%ceili(left));return
 if key=="wide":reveal_all(8.);technique_delays[key]=90.;save_progress();return
 var ids:Array[int]=[]
 if key=="beam":ids=frontal(32.,.83,0.,28)
 elif key=="wave":ids=frontal(22.,.5,.80,50)
 else:
  var origin_id:=aim_id(36.)
  if origin_id<0:status("発動の中心にする人物に照準を合わせてください。");return
  var origin:=person_position(origin_id)
  for id:int in nearby(origin,13.):
   if clear_sight(origin+Vector3.UP,person_position(id)+Vector3.UP):ids.append(id)
   if ids.size()>=96:break
 technique_delays[key]=25. if key=="beam" else 36. if key=="wave" else 48.
 suppress_saves=true
 for id in ids:resolve(id,Rules.Source.SPECIAL)
 suppress_saves=false;save_progress()
 if run.located:status("本物の反応を記録。手持ちスキャナーで最終確認してください。")
 else:status("%s　%d人を解析"%[Rules.SKILLS[key].name,ids.size()])
