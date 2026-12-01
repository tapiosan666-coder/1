extends Node
## Publicly usable venues have an observed approach, the original machine and their own input context.
const STATIONS := {
 "rhythm":{"stand":Vector3(119.922,10.875,34.209),"face":Vector3(119.651,11.955,35.745),"name":"PULSE PARADE","caption":"リズムゲームを遊ぶ"},
 "photo":{"stand":Vector3(465.867,10.875,-28.326),"face":Vector3(465.849,12.15,-26.779),"name":"フォトブース","caption":"記念フォトを撮る"}
}
var game
var near_station:=""
var state:=""
var prompt:Label
var screen:PanelContainer
var column:VBoxContainer
var subhead:Label
var chart:Dictionary
var notes:Array=[]
var judgement:Array=[]
var music:AudioStreamPlayer
var cursor:=0
var track_time:=0.0
var hits:=0
var combo:=0
var peak:=0
var points:=0
var best:=0
var best_path:="user://pulse-parade-v39.cfg"
var clock:=0.
var hints:Label
var lane:Control
var beat_feedback:=""
var feedback_until:=0.
var studio:SubViewport
var subject
var camera:Camera3D
var portrait_out:Label
var background:Environment
var frame:=0
var palette:=[Color("#afc8c0"),Color("#e4b7bf"),Color("#a9c8e4")]
var pulse_sfx
var score_buttons:Array[Button]=[]
var expression_key:="smile"
var shooting:=false

func setup(g)->void:
 name="MallVenues";game=g
 prompt=Label.new();prompt.add_theme_font_override("font",game.font);prompt.add_theme_font_size_override("font_size",23)
 prompt.add_theme_constant_override("outline_size",7);prompt.mouse_filter=Control.MOUSE_FILTER_IGNORE
 game.ui.root.add_child(prompt);prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
 prompt.offset_left=-380;prompt.offset_right=380;prompt.offset_top=-196;prompt.offset_bottom=-148;prompt.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;prompt.hide()
 var cfg:=ConfigFile.new()
 if cfg.load(best_path)==OK:best=maxi(0,int(cfg.get_value("record","score",0)))
 chart=game.read_json("res://source/v39field/rhythm.json")
 music=AudioStreamPlayer.new();add_child(music)

func _process(dt:float)->void:
 if game==null:return
 if state!="" and game.ui.overlay!="venue":
  shutdown(false);return
 if state=="rhythm":
  if music.stream==null:return
  if music.playing:
   track_time=maxf(track_time,music.get_playback_position()+AudioServer.get_time_since_last_mix()-AudioServer.get_output_latency())
  elif track_time>.2:
   finish_round();return
  while cursor<notes.size() and float(notes[cursor][0])<track_time-.23:
   if judgement[cursor]==0:judgement[cursor]=-1;combo=0
   cursor+=1
  if track_time>=float(chart.end):finish_round();return
  lane.queue_redraw()
  if track_time>=feedback_until:beat_feedback=""
  subhead.text="%05d     COMBO %02d     %s" % [points,combo,beat_feedback]
  return
 if state!="":return
 clock-=dt
 if clock>0.:return
 clock=.2
 near_station=nearest()
 prompt.visible=near_station!=""
 if prompt.visible:prompt.text="T   "+str(STATIONS[near_station].caption)

func nearest()->String:
 if game.ui.overlay!="" or not game.player.input_enabled:return ""
 for key:String in STATIONS:
  var s:Dictionary=STATIONS[key];var p:Vector3=game.player.global_position
  if absf(p.y-s.stand.y)>.52 or p.distance_to(s.stand)>1.95:continue
  var eye:Vector3=game.player.camera.global_position
  var direction:Vector3=(s.face-eye).normalized()
  if -game.player.camera.global_basis.z.dot(direction)<.40:continue
  var q:=PhysicsRayQueryParameters3D.create(eye,s.face-direction*.30,1,[game.player.get_rid()])
  var hit:Dictionary=game.get_world_3d().direct_space_state.intersect_ray(q)
  if not hit.is_empty() and Vector3(hit.position).distance_to(s.face)>.93:continue
  return key
 return ""

func _input(e:InputEvent)->void:
 if game==null or not e is InputEventKey or not e.pressed or e.echo:return
 if state!="":
  if e.keycode in [KEY_ESCAPE,KEY_T]:shutdown(true)
  elif state=="rhythm" and e.keycode in [KEY_LEFT,KEY_DOWN,KEY_RIGHT,KEY_D,KEY_F,KEY_G]:
   var k:int=0 if e.keycode in [KEY_LEFT,KEY_D] else (1 if e.keycode in [KEY_DOWN,KEY_F] else 2)
   strike(k)
  elif state in ["rhythm_ready","score"] and e.keycode==KEY_ENTER:start_round()
  else:return
  get_viewport().set_input_as_handled()
 elif e.keycode==KEY_T:
  var target:=nearest()
  if target!="":
   open_station(target);get_viewport().set_input_as_handled()

func ink_label(text:String,size:int)->Label:
 var lbl:=Label.new();lbl.text=text;lbl.add_theme_font_override("font",game.font);lbl.add_theme_font_size_override("font_size",size);return lbl

func action(parent:Control,label:String,fn:Callable)->Button:
 var b:=Button.new();b.text=label;b.custom_minimum_size.y=46;b.pressed.connect(fn);parent.add_child(b);return b

func open_station(key:String)->void:
 if not STATIONS.has(key) or state!="":return
 game.ui.close();game.ui.overlay="venue";game.ui.pause_player(true)
 prompt.hide();screen=PanelContainer.new();game.ui.root.add_child(screen)
 screen.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
 screen.offset_left=-485;screen.offset_right=485;screen.offset_top=-394;screen.offset_bottom=394
 var style:=StyleBoxFlat.new();style.bg_color=Color("#101e29") if key=="rhythm" else Color("#354049")
 style.content_margin_left=36;style.content_margin_right=36;style.content_margin_top=25;style.content_margin_bottom=22;style.set_corner_radius_all(12);screen.add_theme_stylebox_override("panel",style)
 column=VBoxContainer.new();column.add_theme_constant_override("separation",14);screen.add_child(column)
 column.add_child(ink_label(str(STATIONS[key].name),40));subhead=ink_label("",24);column.add_child(subhead)
 if key=="rhythm":rhythm_setup()
 else:photo_setup()

func rhythm_setup()->void:
 state="rhythm_ready";subhead.text="最高得点   %05d" % best
 lane=Control.new();lane.custom_minimum_size=Vector2(800,360);lane.mouse_filter=Control.MOUSE_FILTER_IGNORE;column.add_child(lane);lane.draw.connect(draw_lane)
 hints=ink_label("光がラインに重なったら、左・下・右の矢印キーか下のボタンを押してください。",20);column.add_child(hints)
 var keys:=HBoxContainer.new();column.add_child(keys)
 for i in 3:
  var b:=action(keys,["←    D","↓    F","→    G"][i],strike.bind(i));b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;score_buttons.append(b)
 var actions:=HBoxContainer.new();column.add_child(actions);action(actions,"スタート   Enter",start_round);action(actions,"台を離れる   Esc",shutdown.bind(true))

func start_round()->void:
 if state not in ["rhythm_ready","score"]:return
 state="rhythm";notes=chart.notes;judgement.resize(notes.size());judgement.fill(0)
 track_time=0.;cursor=0;hits=0;combo=0;peak=0;points=0;beat_feedback="";feedback_until=0.
 music.stream=load("res://assets/v39field/pulse-parade.wav");music.volume_db=linear_to_db(maxf(.0001,game.ui.settings.sound_level*.72));music.play()
 hints.text="左・下・右  /  D・F・G     白いラインに合わせて入力"

func strike(index:int)->void:
 if state!="rhythm":return
 var next:=-1;var delta:=.211
 for i in range(cursor,notes.size()):
  var difference:float=float(notes[i][0])-track_time
  if difference>.21:break
  if judgement[i]==0 and int(notes[i][1])==index and absf(difference)<delta:next=i;delta=absf(difference)
 if next<0:
  combo=0;return
 judgement[next]=1;hits+=1;combo+=1;peak=maxi(peak,combo);points+=(1000 if delta<=.1 else 600)+mini(100,combo*4)
 beat_feedback="PERFECT" if delta<=.1 else "GOOD";feedback_until=track_time+.38;lane.queue_redraw()

func draw_lane()->void:
 var w:=lane.size.x;var h:=lane.size.y;var palette2:=[Color("#8ce4d3"),Color("#ffc187"),Color("#dd9ad8")]
 lane.draw_rect(Rect2(Vector2.ZERO,lane.size),Color("#0a141c"));var target:=h-42.
 for k in 3:
  var x:=w*(k+.5)/3.
  lane.draw_rect(Rect2(x-w/8,0,w/4,h),Color("#172c35"));lane.draw_line(Vector2(x-w/8,target),Vector2(x+w/8,target),Color.WHITE,3)
 if state!="rhythm":return
 for i in range(cursor,notes.size()):
  var delta:float=float(notes[i][0])-track_time
  if delta>2.4:break
  if judgement[i]!=0:continue
  var k:int=notes[i][1];var x:=w*(k+.5)/3.;var y:=target-delta*target/2.35
  lane.draw_rect(Rect2(x-w*.106,y-6,w*.212,12),palette2[k])

func finish_round()->void:
 state="score";music.stop();lane.queue_redraw()
 best=maxi(best,points);var cfg:=ConfigFile.new();cfg.set_value("record","score",best)
 if cfg.save(best_path)!=OK:hints.text="今回の記録を保存できませんでした。"
 else:hints.text="最高得点   %05d     Enter でもう一度" % best
 subhead.text="%05d 点    成功 %d / %d    最大コンボ %d" % [points,hits,notes.size(),peak]

func photo_setup()->void:
 state="photo";subhead.text="館内のモデルでポートレートを撮影"
 var row:=HBoxContainer.new();row.add_theme_constant_override("separation",25);column.add_child(row)
 var holder:=SubViewportContainer.new();holder.stretch=true;holder.custom_minimum_size=Vector2(420,524);row.add_child(holder)
 studio=SubViewport.new();studio.msaa_3d=Viewport.MSAA_2X;studio.size=Vector2i(420,524);studio.own_world_3d=true;studio.render_target_update_mode=SubViewport.UPDATE_ONCE;holder.add_child(studio)
 var environment:=WorldEnvironment.new();background=Environment.new();background.background_mode=Environment.BG_COLOR
 background.background_color=palette[0];background.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;background.ambient_light_color=Color("#fff0e4");background.ambient_light_energy=.48;environment.environment=background;studio.add_child(environment)
 subject=load("res://female_visual_v20.gd").new();studio.add_child(subject)
 camera=Camera3D.new();camera.fov=33;studio.add_child(camera);camera.current=true
 for spec:Array in [[Vector3(-2,3,-2),Color("#ffe5cf"),1.55],[Vector3(1.9,2,1),Color("#c8dbff"),1.15]]:
  var l:=DirectionalLight3D.new();l.light_color=spec[1];l.light_energy=spec[2];studio.add_child(l);l.position=spec[0];l.look_at(Vector3(0,1.,0))
 var stamp_layer:=CanvasLayer.new();studio.add_child(stamp_layer)
 var stamp:=Label.new();stamp.text="FIND YOURSELF   /   A 03\n"+Time.get_date_string_from_system();stamp.position=Vector2(18,16);stamp.modulate=Color("#f5f1e8")
 stamp.add_theme_font_override("font",game.font);stamp.add_theme_font_size_override("font_size",15);stamp.add_theme_constant_override("outline_size",2);stamp.add_theme_color_override("font_outline_color",Color("#433c4b"));stamp_layer.add_child(stamp)
 var options:=VBoxContainer.new();options.size_flags_horizontal=Control.SIZE_EXPAND_FILL;options.add_theme_constant_override("separation",10);row.add_child(options)
 for exp_name:String in ["smile","happy","surprised"]:
  action(options,{"smile":"微笑み","happy":"喜び","surprised":"驚き"}[exp_name],set_photo.bind(exp_name))
 action(options,"背景・アングルを変える",rotate_photo);action(options,"撮影してPNGを保存",take_photo);action(options,"ブースを出る   Esc",shutdown.bind(true))
 portrait_out=ink_label("写真はこの端末に保存されます。",19);column.add_child(portrait_out);set_photo("smile")

func rotate_photo()->void:
 frame=(frame+1)%3;set_photo(expression_key)

func set_photo(value:String)->void:
 expression_key=value
 subject.deterministic_pose("Idle",.52+frame*.38)
 subject.set_expression(value,true);background.background_color=palette[frame]
 camera.position=[Vector3(.06,1.59,-1.15),Vector3(-.43,1.52,-1.35),Vector3(.35,1.55,-1.25)][frame]
 camera.look_at(Vector3(0,1.33,0));studio.render_target_update_mode=SubViewport.UPDATE_ONCE

func take_photo()->void:
 if shooting or state!="photo":return
 if DisplayServer.get_name()=="headless":
  portrait_out.text="画面付きで起動すると撮影できます。";return
 shooting=true
 studio.render_target_update_mode=SubViewport.UPDATE_ONCE
 await RenderingServer.frame_post_draw
 if state!="photo" or not is_instance_valid(studio):shooting=false;return
 var image:=studio.get_texture().get_image()
 if image==null or image.is_empty():portrait_out.text="カメラの画像を取得できませんでした。";shooting=false;return
 var postcard:=Image.create_empty(image.get_width()+28,image.get_height()+48,false,Image.FORMAT_RGB8)
 postcard.fill(Color("#fff8ef"));image.convert(Image.FORMAT_RGB8);postcard.blit_rect(image,Rect2i(Vector2i.ZERO,image.get_size()),Vector2i(14,14))
 var folder:=ProjectSettings.globalize_path("user://photos")
 var err:=DirAccess.make_dir_recursive_absolute(folder)
 var basename:="A3F-"+Time.get_datetime_string_from_system().replace(":","-")+"-"+str(Time.get_ticks_usec())+".png"
 if err==OK:err=postcard.save_png(folder.path_join(basename))
 portrait_out.text=("保存先  "+folder.path_join(basename)) if err==OK else ("保存できませんでした  "+error_string(err))
 portrait_out.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 if err==OK and game.field_kit!=null:game.field_kit.play_sound("hit",1.3)
 shooting=false

func shutdown(close_interface:bool)->void:
 state="";music.stop();music.stream=null
 if is_instance_valid(screen):screen.hide();screen.queue_free()
 screen=null;studio=null;subject=null;camera=null;score_buttons.clear();shooting=false
 if close_interface and game.ui.overlay=="venue":game.ui.close()

func _exit_tree()->void:
 if is_instance_valid(music):music.stop();music.stream=null
