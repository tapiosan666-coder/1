extends Node3D

const Inventory = preload("res://field_inventory_v39.gd")
const Companion = preload("res://field_companion_v39.gd")
const Sfx = preload("res://field_sounds_v39.gd")
var game
var hunt
var bag
var cat
var cats:Array=[]
var mobility
var audio
var case_model:PackedScene
var cases:Array[Node3D]=[]
var stops:Array=[]
var pack:PanelContainer
var bag_list:VBoxContainer
var reader:Node3D
var optics:Node3D
var readout:Label3D
var speech:Label3D
var speech_timer:=0.0
var update_timer:=0.0
var persist_timer:=0.0
var pending_save:=false
var last_tool_text:=""
var nearest_case:=-1
var notice:Label
var lens_time:=0.
var next_hand_step:=0.

func setup(owner_game,identity) -> void:
 name="FieldKit"
 game=owner_game
 hunt=identity
 var warmup:=preload("res://field_warmup_v40.gd").new()
 warmup.name="FieldPreparation"
 add_child(warmup)
 stops=game.read_json("res://source/v39field/dispatch.json")
 audio=Sfx.new()
 add_child(audio)
 mobility=load("res://field_mobility_v39.gd").new()
 add_child(mobility);mobility.setup(game,hunt)
 for i in 3:
  var scout=Companion.new()
  add_child(scout);scout.slot=i;scout.setup(game,hunt);cats.append(scout)
 cat=cats[0]
 speech=Label3D.new()
 speech.font=game.font;speech.font_size=42;speech.pixel_size=.0019;speech.outline_size=11
 speech.modulate=Color("#fff6dd");speech.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 add_child(speech);speech.hide()
 notice=Label.new();notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
 notice.offset_left=-400;notice.offset_right=400;notice.offset_top=-140;notice.offset_bottom=-100
 notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 notice.add_theme_font_override("font",game.font);notice.add_theme_font_size_override("font_size",24)
 notice.add_theme_constant_override("outline_size",7);notice.mouse_filter=Control.MOUSE_FILTER_IGNORE
 game.ui.root.add_child(notice)
 hunt.run_started.connect(restore)
 hunt.run_restored.connect(restore)
 hunt.returned_to_explore.connect(leave)
 hunt.scanned.connect(scan_sound)
 if hunt.active:restore()

func make_reader()->void:
 reader=load("res://assets/v39field/reader.glb").instantiate()
 game.player.camera.add_child(reader)
 reader.position=Vector3(.155,-.111,-.278)
 reader.rotation=Vector3(.87,.04,-.19)
 var glove:Node3D=load("res://assets/v39field/glove.glb").instantiate()
 reader.add_child(glove)
 optics=load("res://assets/v39field/optics.glb").instantiate()
 reader.add_child(optics)
 optics.hide()
 for child in reader.find_children("*","GeometryInstance3D",true,false):
  child.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 readout=Label3D.new();readout.font=game.font;readout.font_size=28;readout.pixel_size=.00022
 readout.modulate=Color("#94ffe1");readout.outline_size=0;readout.rotation.x=-PI/2
 readout.position=Vector3(0,.066,-.005);reader.add_child(readout)

func make_pack()->void:
 pack=PanelContainer.new();pack.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
 pack.offset_left=-382;pack.offset_right=382;pack.offset_top=-337;pack.offset_bottom=337
 var style:=StyleBoxFlat.new();style.bg_color=Color("#122a31");style.content_margin_left=32;style.content_margin_top=25;style.content_margin_right=32;style.content_margin_bottom=24;style.set_corner_radius_all(12)
 pack.add_theme_stylebox_override("panel",style);pack.add_theme_font_override("font",game.font)
 game.ui.root.add_child(pack);pack.hide();bag_list=VBoxContainer.new();bag_list.add_theme_constant_override("separation",7);pack.add_child(bag_list)

func restore()->void:
 clean_cases()
 if reader==null:make_reader()
 if case_model==null:case_model=load("res://assets/v39field/case.glb")
 if pack==null:make_pack()
 var data:Dictionary=hunt.extras.get("field",{})
 var seed_value:int=int(data.get("seed",randi()))
 var points:Array[Vector3]=[]
 var index:Dictionary={}
 for stop:Dictionary in stops:
  var p:Vector3=game.v3(stop.pos)
  points.append(p);index[p]=stop
 bag=Inventory.new(points,seed_value)
 for key:String in bag.inventory:
  bag.inventory[key]=clampi(int(data.get("inventory",{}).get(key,0)),0,10)
 if bag.ITEMS.has(str(data.get("selected",""))):bag.selected=data.selected
 bag.cart_left=clampf(float(data.get("cart",0)),0,30)
 bag.clock_left=clampf(float(data.get("clock",0)),0,12)
 bag.disco_left=clampf(float(data.get("disco",0)),0,12)
 for i in bag.chests.size():
  var row:Dictionary=bag.chests[i]
  var stop:Dictionary=index[row.pos]
  row.opened=i in data.get("opened",[])
  var node:Node3D=case_model.instantiate();add_child(node);node.position=row.pos;node.rotation.y=float(stop.yaw)+PI
  var marker:=Label3D.new();marker.font=game.font;marker.font_size=22;marker.pixel_size=.00085;marker.modulate=Color("#132b31");marker.outline_size=0
  marker.text="FY   /   %02d" % (i+1)
  marker.position=Vector3(0,.19,.26);node.add_child(marker)
  node.visible=not row.opened
  cases.append(node)
 hunt.extras.field={"seed":seed_value}
 for scout in cats:scout.reset()
 persist(true)

func flush_state()->void:
 if bag!=null:persist(false)

func persist(flush:bool)->void:
 if bag==null or not hunt.extras.has("field"):return
 var opened:Array=[]
 for i in bag.chests.size():
  if bag.chests[i].opened:opened.append(i)
 var data:Dictionary=hunt.extras.field
 data.merge({"opened":opened,"inventory":bag.inventory.duplicate(),"selected":bag.selected,"clock":bag.clock_left,"cart":bag.cart_left,"disco":bag.disco_left},true)
 if flush:
  hunt.save_progress()
  pending_save=false
 else:pending_save=true

func clean_cases()->void:
 for node in cases:
  node.hide();node.queue_free()
 cases.clear()

func leave()->void:
 clean_cases()
 if reader!=null:reader.hide()
 if pack!=null:pack.hide()
 for scout in cats:scout.reset()
 bag=null;nearest_case=-1
 notice.text=""
 set_movement(false)

func set_movement(is_playing:bool)->void:
 var p:CharacterBody3D=game.player
 p.hunt_jump_enabled=is_playing
 p.hunt_air_jump=is_playing and int(hunt.run.upgrades.double_jump)>0
 p.hunt_sprint_scale=1.+.25*int(hunt.run.upgrades.sprint) if is_playing else 1.
 p.hunt_cart_scale=1.7 if is_playing and bag!=null and bag.cart_left>0. else 1.

func freeze_active()->bool:
 return bag!=null and hunt.active and bag.clock_left>0.

func scan_sound(_id:int,result:int,source:int)->void:
 if result in [2,3,4,1]:
  lens_time=.24
  var key:="found" if result in [3,4] else ("fall" if result==2 else "hit")
  play_sound(key,1.16 if source==2 else 1.)

func play_sound(key:String,pitch:float=1.)->void:
 if game.ui.settings.sound_level<=.001:return
 audio.gain=game.ui.settings.sound_level
 audio.play(key,pitch)

func _physics_process(dt:float)->void:
 if hunt==null:return
 var play:bool=hunt.active_play()
 set_movement(play)
 if reader!=null:
  reader.visible=play
  optics.visible=hunt.gun_equipped
 if pack!=null and pack.visible and game.ui.overlay!="pack":pack.hide()
 var sightseeing:bool=game.ui.overlay=="" and (not hunt.active or play)
 speech_timer-=dt
 if speech_timer<=0.:
  speech_timer=.22
  update_speech(sightseeing)
 if not play or bag==null:
  notice.hide()
  return
 notice.show()
 var timed:bool=bag.cart_left>0. or bag.clock_left>0. or bag.disco_left>0.
 bag.tick(dt)
 if timed:
  persist_timer+=dt
  if persist_timer>1.:
   persist(false);persist_timer=0.
 if bag.disco_left>0. and bag.disco_beat<=0.:
  bag.disco_beat=2.;area_scan(game.player.global_position,16.,20);play_sound("sonar",.85)
 lens_time=maxf(0,lens_time-dt)
 if reader.visible:
  var charge:float=hunt.charge_ratio
  next_hand_step+=dt*minf(8.,Vector2(game.player.velocity.x,game.player.velocity.z).length()*1.9)
  reader.position.y=-.116+sin(next_hand_step)*.002+charge*.013
  var text:="LOCK" if lens_time>.02 else ("%02d %%" % roundi(charge*100.) if charge>.0 else "READY")
  if hunt.gun_equipped:text="RELOAD" if hunt.reload_left>0. else "R  %02d" % hunt.ammo
  if text!=last_tool_text:readout.text=text;last_tool_text=text
 update_timer-=dt
 if update_timer<=0.:
  update_timer=.23
  nearest_case=-1
  var distance:=2.6
  for i in cases.size():
   if bag.chests[i].opened:continue
   var p:=cases[i].global_position
   var span:float=p.distance_to(game.player.global_position)
   if absf(p.y-game.player.global_position.y)<.65 and span<distance and hunt.clear_sight(game.player.camera.global_position,p+Vector3.UP*.45):
    nearest_case=i;distance=span
  if nearest_case>=0:notice.text="G   探索ケースを開ける"
  elif bag.clock_left>0.:notice.text="時間停止   %.0f 秒" % ceilf(bag.clock_left)
  elif bag.cart_left>0.:notice.text="スーパーカート   %.0f 秒" % ceilf(bag.cart_left)
  elif bag.disco_left>0.:notice.text="ディスコフィーバー   %.0f 秒" % ceilf(bag.disco_left)
  else:notice.text=""
  if pending_save and not timed:persist(true)

func update_speech(available:bool)->void:
 speech.hide()
 if not available:return
 var eye:Vector3=game.player.camera.global_position
 var forward:Vector3=-game.player.camera.global_basis.z
 var head_point:=Vector3.INF
 var line:=""
 var best:=3.4
 if hunt.active and hunt.run!=null:
  for id:int in hunt.nearby(game.player.global_position,3.3):
   var foot:Vector3=hunt.person_position(id)
   var head:=foot+Vector3.UP*1.55;var delta:=head-eye
   if delta.length()>best or forward.dot(delta.normalized())<.5 or not hunt.clear_sight(eye,head):continue
   best=delta.length();head_point=head+Vector3.UP*.47
   line=["このお店、気になるな。","次は上の階へ行こうかな。","いい香りがする。","あ、あっちに案内板。"][id%4]
 if line!="":
  speech.text=line;speech.global_position=head_point;speech.show()

func _input(event:InputEvent)->void:
 if hunt==null or not hunt.active or not event is InputEventKey or not event.pressed or event.echo:return
 var key:int=event.keycode
 if game.ui.overlay=="pack":
  if key in [KEY_ESCAPE,KEY_I]:
   game.ui.close();pack.hide();get_viewport().set_input_as_handled()
  return
 if not hunt.active_play():return
 if key==KEY_Y and int(hunt.run.upgrades.cat)>0:
  var id:int=hunt.aim_id(16.)
  if id<0:
   for scout in cats:scout.reset()
   hunt.status("探索猫を呼び戻しました")
  else:
   cat.direct(id);hunt.status("探索猫に調査を指示しました")
 elif key==KEY_G and nearest_case>=0:open_case(nearest_case)
 elif key==KEY_I:open_pack()
 elif key==KEY_X:use_item(bag.selected)
 else:return
 get_viewport().set_input_as_handled()

func open_case(index:int)->bool:
 if not hunt.active_play() or bag==null or index<0 or index>=cases.size():return false
 var p:=cases[index].global_position
 if game.player.global_position.distance_to(p)>2.65 or not hunt.clear_sight(game.player.camera.global_position,p+Vector3.UP*.45):return false
 var key:String=bag.open(index)
 if key.is_empty():return false
 cases[index].hide();nearest_case=-1
 hunt.status("%sのケース  ·  %s を入手" % [bag.chests[index].rarity,bag.ITEMS[key].name])
 play_sound("reload",1.22);persist(true);return true

func open_pack()->void:
 if bag==null:return
 game.ui.close();game.ui.overlay="pack";game.ui.pause_player(true)
 for node in bag_list.get_children():bag_list.remove_child(node);node.queue_free()
 var title:=Label.new();title.text="探索バッグ";title.add_theme_font_size_override("font_size",34);bag_list.add_child(title)
 for item:String in bag.ITEMS:
  var b:=Button.new()
  var count:int=bag.inventory[item]
  b.disabled=count<1
  b.text="%s  × %d     %s" % [bag.ITEMS[item].name,count,bag.ITEMS[item].detail]
  b.alignment=HORIZONTAL_ALIGNMENT_LEFT;b.custom_minimum_size.y=46
  b.pressed.connect(select_item.bind(item))
  bag_list.add_child(b)
 var close:=Button.new();close.text="閉じる  [ I ]";close.pressed.connect(func():game.ui.close();pack.hide());bag_list.add_child(close);pack.show()
 close.grab_focus()

func select_item(key:String)->void:
 bag.selected=key;persist(true);pack.hide();game.ui.close()
 hunt.status("%s を装備   X で使用" % bag.ITEMS[key].name)

func area_scan(at:Vector3,radius:float,limit:int)->void:
 var ids:Array=hunt.nearby(at,radius)
 ids.sort_custom(func(a,b):return at.distance_squared_to(hunt.person_position(a))<at.distance_squared_to(hunt.person_position(b)))
 var count:=0
 var outer_batch:bool=hunt.suppress_saves
 hunt.suppress_saves=true
 for id:int in ids:
  var target:Vector3=hunt.person_position(id)
  if absf(target.y-at.y)>2.1 or not hunt.clear_sight(at+Vector3.UP*.95,target+Vector3.UP):continue
  hunt.resolve(id,2);count+=1
  if count>=limit:break
 hunt.suppress_saves=outer_batch
 if count>0 and not outer_batch:hunt.save_progress()

func use_item(key:String)->bool:
 if not hunt.active_play() or bag==null or bag.inventory.get(key,0)<1:
  if hunt.active:hunt.status("バッグに使える道具がありません")
  return false
 var eye:Vector3=game.player.camera.global_position
 var player:Vector3=game.player.global_position
 var id:int=hunt.aim_id(40.) if key=="chain" else -1
 if key=="chain" and id<0:
  hunt.status("連鎖の起点になる分身に照準を合わせてください");return false
 var patch:=player
 if key in ["hole","laser"]:
  var end:Vector3=eye-game.player.camera.global_basis.z*(11. if key=="hole" else 40.)
  var query:=PhysicsRayQueryParameters3D.create(eye,end,1,[game.player.get_rid()])
  var hit:=get_world_3d().direct_space_state.intersect_ray(query)
  var center:Vector3=end if hit.is_empty() else Vector3(hit.position)+Vector3(hit.normal)*.10
  # Keep scans on the shooter's floor unless a genuine visible landing was aimed at.
  if absf(center.y-player.y)>2.2:center.y=player.y
  patch=center
 if not bag.consume(key):return false
 var outer_batch:bool=hunt.suppress_saves
 hunt.suppress_saves=true
 match key:
  "cart":bag.cart_left=30.
  "clock":bag.clock_left=12.
  "disco":bag.disco_left=12.;bag.disco_beat=0.
  "sonar":hunt.reveal_all(8.)
  "magnet":hunt.attract_near(player,10.)
  "hole","laser":area_scan(patch,18. if key=="hole" else 14.,200)
  "chain":
   var seen:Dictionary={}
   while id>=0 and seen.size()<200:
    seen[id]=true;var here:Vector3=hunt.person_position(id);hunt.resolve(id,2);id=-1
    var nearest:=8.1
    for nxt:int in hunt.nearby(here,8.):
     var there:Vector3=hunt.person_position(nxt);var dist:=here.distance_to(there)
     if seen.has(nxt) or dist>=nearest or not hunt.clear_sight(here+Vector3.UP,there+Vector3.UP):continue
     nearest=dist;id=nxt
 hunt.suppress_saves=outer_batch
 hunt.status(bag.ITEMS[key].name+" を使用")
 play_sound("sonar");persist(true);return true

func _notification(what:int)->void:
 if what==NOTIFICATION_WM_CLOSE_REQUEST and bag!=null and hunt!=null and hunt.active:persist(true)
