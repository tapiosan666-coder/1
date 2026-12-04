extends Node
## Optional observations shared by the walking map and its destination pins.
const STOPS := "res://assets/v42/walks/stops.json"
const SAVE := "user://mall-walk-notes.cfg"
var game
var stops:Array=[]
var seen:Dictionary={}
var candidate:=""
var dwell:=0.
var timer:=0.
var banner:Label
var banner_time:=0.

func setup(owner_game)->void:
 game=owner_game
 name="MallWalkNotes"
 stops=game.read_json(STOPS)
 var file:=ConfigFile.new()
 if file.load(SAVE)==OK:
  for row:Dictionary in stops:
   if file.has_section_key("visits",row.id):seen[row.id]=true
 var map=game.ui.map
 map.walks=self
 if map.destination_index_ready:map.index_destinations()
 banner=Label.new()
 banner.add_theme_font_size_override("font_size",19)
 banner.add_theme_font_override("font",game.font)
 banner.add_theme_constant_override("outline_size",6)
 banner.add_theme_color_override("font_color",Color("#fff0ce"))
 banner.mouse_filter=Control.MOUSE_FILTER_IGNORE
 game.ui.root.add_child(banner)
 banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
 banner.offset_left=-405
 banner.offset_right=405
 banner.offset_top=-150
 banner.offset_bottom=-108
 banner.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 banner.hide()

func _physics_process(dt:float)->void:
 if not banner or not game.player:return
 banner_time=maxf(0.,banner_time-dt)
 banner.visible=banner_time>0. and game.ui.overlay==""
 timer+=dt
 if timer<.30:return
 var interval:=minf(timer,.45)
 timer=0.
 if game.ui.overlay!="" or not game.player.input_enabled:
  candidate=""
  dwell=0.
  return
 observe(interval)

func observe(interval:float)->void:
 var camera:Camera3D=game.player.camera
 var at:Vector3=game.player.global_position
 var best:Dictionary={}
 var nearest:=81.
 for row:Dictionary in stops:
  if seen.has(row.id):continue
  var stand:Vector3=game.v3(row.stand)
  if absf(at.y-stand.y)>1.35:continue
  var distance:=at.distance_squared_to(stand)
  if distance>=nearest:continue
  var aim:Vector3=game.v3(row.look)
  if -camera.global_basis.z.dot(camera.global_position.direction_to(aim))<.57:continue
  var ray:=PhysicsRayQueryParameters3D.create(camera.global_position,aim,1,[game.player.get_rid()])
  var hit:Dictionary=game.get_world_3d().direct_space_state.intersect_ray(ray)
  if not hit.is_empty() and Vector3(hit.position).distance_to(aim)>2.:continue
  nearest=distance
  best=row
 var next_id:String=best.get("id","")
 if next_id!=candidate:
  candidate=next_id
  dwell=0.
 if candidate=="":return
 dwell+=interval
 if dwell<1.15:return
 seen[candidate]=true
 var file:=ConfigFile.new()
 for id:String in seen:file.set_value("visits",id,true)
 if file.save(SAVE)!=OK:push_warning("散策の記録を保存できませんでした。")
 banner.text="散策メモ　"+str(best.name)+"　［M］"
 banner_time=3.7
 candidate=""
 dwell=0.

func map_records(floor_data:Dictionary)->Array:
 var out: Array=[]
 for row:Dictionary in stops:
  if row.wing!=floor_data.wing or row.floor!=floor_data.label:continue
  var stand:Vector3=game.v3(row.stand)
  var local:=Vector2(stand.x,stand.z)-Vector2(429,-46)
  var item:={"kind":"散策メモ","id":row.id,"name":row.name,"note":row.note,"point":[local.x,local.y],"implemented":true,"geometry":[]}
  out.append({"floor":floor_data,"item":item,"title":row.name,"category":"散策メモ","lookup":str(row.name)+" 散策メモ "+str(row.wing)+"館 "+str(row.floor).to_lower()+" "+str(row.id).to_lower()})
 return out
