extends Node3D
## Stream floor-supported specialty services alongside the permanent sales floor.
## Every asset is shared. Shop data is indexed horizontally; inactive floors allocate no nodes.
const SERVICES := "res://assets/v39retail/"
const TABLE := "res://source/v39retail/stations.json"
const PROGRAMS := "res://source/v39retail/service-solids.json"
const CELL := 24.
var game
var player:Node3D
var guide:Label
var shelf:Label
var shop_heading:Label
var shop_location:Label
var guide_panel:PanelContainer
var guides:Dictionary={}
var selected_site:Dictionary={}
var open_site:=-1
var cells:Dictionary={}
var live:Dictionary={}
var mesh_cache:Dictionary={}
var collision_cache:Dictionary={}
var shapes:Dictionary={}
var elapsed:=0.0
var previous:=Vector3.INF
var available_stations:=0

func setup(scene:Node3D)->void:
 game=scene
 name="V39_Retail_Services"
 player=game.player
 if OS.get_cmdline_user_args().has("--v39-retail-survey"):return
 if not FileAccess.file_exists(TABLE) or not FileAccess.file_exists(PROGRAMS):return
 shapes=game.read_json(PROGRAMS)
 for site:Dictionary in game.read_json(TABLE):
  var p:Vector3=game.v3(site.p)
  var cell:=Vector2i(floori(p.x/CELL),floori(p.z/CELL))
  if not cells.has(cell):cells[cell]=[]
  site.at=p
  cells[cell].append(site)
  available_stations+=1
 update_near()

func mesh_for(key:String)->Mesh:
 if not mesh_cache.has(key):
  var path:=SERVICES+key+".res"
  mesh_cache[key]=load(path) if ResourceLoader.exists(path) else null
 return mesh_cache[key]

func install(site:Dictionary)->void:
 var key: String=site.program
 var mesh:=mesh_for(key)
 if mesh==null:return
 var body:=Node3D.new() if site.kind=="checkout" else StaticBody3D.new()
 body.name=("Service_%s_%d"%[site.id,int(site.index)]).validate_node_name()
 body.set_meta("store_id",site.id)
 body.set_meta("retail_service",site.title)
 body.set_meta("site",site)
 body.position=site.at
 body.rotation.y=float(site.yaw)
 var fitting:=MeshInstance3D.new()
 fitting.mesh=mesh
 fitting.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 fitting.visibility_range_end=47.0 if site.kind=="floor" else 22.0
 var scale_x:float=float(site.width)/float(site.base_width) if site.kind=="floor" else 1.
 var scale_z:float=float(site.depth)/float(site.base_depth) if site.kind=="floor" else 1.
 fitting.scale=Vector3(scale_x,1.,scale_z)
 body.add_child(fitting)
 if site.kind=="floor":
  var cache_key:="%s/%.2f/%.2f"%[key,scale_x,scale_z]
  if not collision_cache.has(cache_key):
   var parts:Array=[]
   for part:Array in shapes[key]:
    var size:=Vector3(float(part[3])*scale_x,part[4],float(part[5])*scale_z)
    var shape:=BoxShape3D.new();shape.size=size
    parts.append([shape,Vector3(float(part[0])*scale_x,part[1],float(part[2])*scale_z)])
   collision_cache[cache_key]=parts
  for part:Array in collision_cache[cache_key]:
   var col:=CollisionShape3D.new();col.shape=part[0];col.position=part[1];body.add_child(col)
 add_child(body);live[site.index]=body

func update_near()->void:
 if not is_instance_valid(player):return
 var point:=player.global_position
 for id:Variant in live.keys():
  var present:Node3D=live[id]
  if absf(present.position.y-point.y)>6.1 or present.position.distance_squared_to(point)>48.*48.:
   remove_child(present);present.queue_free();live.erase(id)
 var cell:=Vector2i(floori(point.x/CELL),floori(point.z/CELL))
 for ix in range(cell.x-2,cell.x+3):
  for iz in range(cell.y-2,cell.y+3):
   for site:Dictionary in cells.get(Vector2i(ix,iz),[]):
    if live.has(site.index):continue
    var at:Vector3=site.at
    var limit:=38. if site.kind=="floor" else 18.
    if absf(at.y-point.y)<3.5 and at.distance_squared_to(point)<limit*limit:install(site)
 previous=point

func _process(delta:float)->void:
 elapsed+=delta
 if elapsed<.20 or not is_instance_valid(player):return
 elapsed=0.
 if player.global_position.distance_squared_to(previous)>1.:update_near()
 refresh_offer()

func focused_service()->Dictionary:
 if not player.input_enabled or not game.ui.overlay.is_empty():return {}
 var camera:Camera3D=player.camera
 if get_viewport().get_camera_3d()!=camera:return {}
 var eye:=camera.global_position
 var forward:Vector3=-camera.global_basis.z
 var winner:Dictionary={}
 var best:=.62
 for placement:Node3D in live.values():
  var site:Dictionary=placement.get_meta("site")
  var at:Vector3=site.at
  if at.distance_squared_to(player.global_position)>3.5*3.5:continue
  var customer:=Vector3(float(site.stand[0]),float(site.stand[1]),float(site.stand[2]))
  if absf(customer.y-player.position.y)>.4 or customer.distance_squared_to(player.global_position)>1.45*1.45:continue
  var target:=at+Vector3.UP*(.92 if site.kind=="floor" else .19)
  var direction:=target-eye
  var score:=forward.dot(direction.normalized())
  if score<=best:continue
  var omit:Array[RID]=[player.get_rid()]
  var ray:=PhysicsRayQueryParameters3D.create(eye,target,1,omit)
  var collision:=get_world_3d().direct_space_state.intersect_ray(ray)
  if not collision.is_empty() and collision.collider!=placement and collision.position.distance_to(target)>.32:continue
  best=score
  winner=site
 return winner

func make_guide()->void:
 var layer:=CanvasLayer.new()
 layer.layer=3
 add_child(layer)
 guide=Label.new()
 guide.add_theme_font_override("font",game.font)
 guide.add_theme_font_size_override("font_size",18)
 guide.add_theme_constant_override("outline_size",5)
 guide.add_theme_color_override("font_outline_color",Color("273331"))
 guide.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
 layer.add_child(guide)
 guide.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
 guide.offset_left=-650
 guide.offset_right=-32
 guide.offset_top=-86
 guide.offset_bottom=-50
 guide_panel=PanelContainer.new()
 guide_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
 layer.add_child(guide_panel)
 guide_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
 guide_panel.offset_left=-438
 guide_panel.offset_right=-32
 guide_panel.offset_top=-100
 guide_panel.offset_bottom=60
 var visual=preload("res://interface/wayfinding.gd")
 guide_panel.theme=visual.theme(game.font)
 guide_panel.add_theme_stylebox_override("panel",visual.surface(visual.INK,22,visual.DESTINATION,3))
 var stack:=VBoxContainer.new();guide_panel.add_child(stack)
 shop_location=visual.caption("",17,visual.ROUTE);stack.add_child(shop_location)
 shop_heading=visual.caption("",27);shop_heading.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;stack.add_child(shop_heading)
 visual.line(stack)
 shelf=visual.caption("",19,visual.SECONDARY);shelf.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 stack.add_child(shelf)
 guide_panel.hide()

func refresh_offer()->void:
 selected_site=focused_service()
 if selected_site.is_empty():
  open_site=-1
  if guide:
   guide.hide()
   guide_panel.hide()
  return
 if not guide:make_guide()
 if open_site!=int(selected_site.index):
  open_site=-1
  guide_panel.hide()
 guide.text="U　売場案内を閉じる" if open_site>=0 else "U　%sの売場案内"%selected_site.title
 guide.show()

func _unhandled_key_input(event:InputEvent)->void:
 if not event is InputEventKey or not event.pressed or event.echo or event.keycode!=KEY_U or not is_instance_valid(player):return
 refresh_offer()
 if selected_site.is_empty():return
 if open_site>=0:
  open_site=-1
  guide_panel.hide()
 else:
  if guides.is_empty():guides=game.read_json("res://source/v39retail/shop-cards.json")
  var id:String=selected_site.id
  var brand:Dictionary=game.brand_registry.get(id,{})
  var items:String=guides.get(id,"")
  shop_location.text="%s館　%s　／　%s"%[selected_site.wing,selected_site.floor,id]
  shop_heading.text=str(brand.get("name",id))
  shelf.text=str(selected_site.title)+("\n\n取扱い・展示\n"+items if not items.is_empty() else "")
  open_site=int(selected_site.index)
  guide_panel.show()
 refresh_offer()
 get_viewport().set_input_as_handled()
