extends CanvasLayer
const Way = preload("res://interface/wayfinding.gd")
var suspended_world:=false
var menu_scrim:ColorRect
var resume_button:Button
var game
var root:Control
var map:Control
var settings_panel:PanelContainer
var lift_panel:PanelContainer
var lift_buttons:VBoxContainer
var settings
var resolution:OptionButton
var caps:OptionButton
var vsync:CheckButton
var graphics:OptionButton
var look:HSlider
var fov:HSlider
var invert:CheckButton
var volume: HSlider
var volume_value: Label
var overlay:String=""
var lift_index:int=-1
func setup(g, restored_settings = null)->void:
 game = g
 settings = restored_settings
 if settings == null:
  settings = load("res://settings_v7.gd").new()
  settings.restore()
 var theme=Way.theme(g.font)
 root=Control.new();root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);root.mouse_filter=Control.MOUSE_FILTER_IGNORE;root.theme=theme;add_child(root)
 map=load("res://map_v7.gd").new();root.add_child(map);map.prebaked_v40=g.a_continuous_v22 and preload("res://atlas_cache_v40.gd").matches("res://source/v32/map-data.json") and preload("res://atlas_cache_v40.gd").matches("res://map_v7.gd") and preload("res://atlas_cache_v40.gd").matches(map.ROOF_SEATS);map.setup(g.read_json("res://source/v22/map-data-integrated.json"if g.a_continuous_v22 else"res://source/v22/map-data-combined.json"if g.c_open_proposal and g.es_site_proposal else"res://source/v15/map-data-C-option.json"if g.c_open_proposal else"res://source/v15/map-data-ES-option.json"if g.es_site_proposal else"res://source/v13/map-data.json"),g.player,g.font,g.brand_registry,g.player.escalators);map.close_requested.connect(close);map.visible=false
 map.details_label.add_theme_stylebox_override("normal",Way.surface(Way.SURFACE,9,Way.DESTINATION,3))
 map.results.add_theme_constant_override("v_separation",9)
 map.location_label.add_theme_color_override("font_color",Way.ROUTE)
 map.summary_label.add_theme_color_override("font_color",Way.SECONDARY)
 map.draw.connect(draw_map_key)
 menu_scrim=ColorRect.new()
 menu_scrim.color=Color(0.025,0.053,0.075,.63)
 menu_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 root.add_child(menu_scrim);menu_scrim.hide()
 settings_panel=PanelContainer.new()
 root.add_child(settings_panel)
 settings_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
 settings_panel.offset_left=-650;settings_panel.offset_right=650
 settings_panel.offset_top=-427;settings_panel.offset_bottom=427
 settings_panel.add_theme_stylebox_override("panel",Way.surface(Way.INK,36,Way.DESTINATION,3))
 var layout:=HBoxContainer.new();layout.add_theme_constant_override("separation",50);settings_panel.add_child(layout)
 var nav:=VBoxContainer.new();nav.custom_minimum_size.x=402;layout.add_child(nav)
 nav.add_child(Way.caption("FIND YOURSELF",20,Way.ROUTE))
 nav.add_child(Way.caption("散策メニュー",46))
 var section:=TextureRect.new()
 section.texture=preload("res://interface/atrium-section.png")
 section.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 section.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
 section.size_flags_vertical=Control.SIZE_EXPAND_FILL
 section.mouse_filter=Control.MOUSE_FILTER_IGNORE;nav.add_child(section)
 var map_button:=Button.new();map_button.text="館内マップ　 M";map_button.pressed.connect(show_map);nav.add_child(map_button)
 resume_button=Button.new();resume_button.text="散策に戻る　 Esc";resume_button.pressed.connect(close);nav.add_child(resume_button)
 var v:=VBoxContainer.new();v.size_flags_horizontal=Control.SIZE_EXPAND_FILL;v.add_theme_constant_override("separation",9);layout.add_child(v)
 v.add_child(Way.caption("環境設定",32));Way.line(v)
 resolution=OptionButton.new()
 for text in ["1920 × 1080","2560 × 1440","3840 × 2160"]:resolution.add_item(text)
 resolution.select(settings.resolution_index);setting_row(v,"画面解像度",resolution)
 caps=OptionButton.new()
 for text in ["30 FPS","60 FPS","120 FPS","144 FPS","無制限"]:caps.add_item(text)
 caps.select(settings.LIMITS.find(settings.fps_limit));setting_row(v,"FPS 上限",caps)
 vsync=CheckButton.new();vsync.text="VSync";vsync.button_pressed=settings.vsync;v.add_child(vsync)
 Way.line(v)
 graphics = OptionButton.new()
 for quality: String in settings.GRAPHICS_NAMES:
  graphics.add_item(quality)
 graphics.select(settings.graphics_index)
 setting_row(v,"描画品質",graphics)
 var volume_heading := HBoxContainer.new()
 var volume_label := Label.new()
 volume_label.text = "環境音・足音"
 volume_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
 volume_heading.add_child(volume_label)
 volume_value = Label.new()
 volume_heading.add_child(volume_value)
 v.add_child(volume_heading)
 volume = HSlider.new()
 volume.min_value = 0
 volume.max_value = 100
 volume.step = 1
 volume.custom_minimum_size.y = 32
 volume.value_changed.connect(func(level: float): volume_value.text = "%d%%" % int(level))
 volume.value = settings.sound_level * 100.0
 volume_value.text = "%d%%" % int(volume.value)
 v.add_child(volume)
 look=preference_slider(v,"マウス感度",.35,2.50,.05,settings.look_sensitivity)
 fov=preference_slider(v,"視野角",60.,95.,1.,settings.field_of_view)
 invert=CheckButton.new();invert.text="マウスの上下を反転";invert.button_pressed=settings.inverted_y;v.add_child(invert)
 apply_camera_settings()
 Way.line(v)
 var actions := HBoxContainer.new()
 actions.add_theme_constant_override("separation",16)
 var quit_game := Button.new()
 quit_game.text = "ゲームを終了"
 quit_game.custom_minimum_size.x = 158
 quit_game.pressed.connect(func(): get_tree().quit())
 nav.add_child(quit_game)
 var apply := Button.new()
 apply.text = "適用して保存"
 apply.size_flags_horizontal = Control.SIZE_EXPAND_FILL
 apply.pressed.connect(func():
  settings.resolution_index = resolution.selected
  settings.fps_limit = settings.LIMITS[caps.selected]
  settings.vsync = vsync.button_pressed
  settings.graphics_index = graphics.selected
  settings.sound_level = volume.value / 100.0
  settings.look_sensitivity=look.value
  settings.field_of_view=fov.value
  settings.inverted_y=invert.button_pressed
  apply_camera_settings()
  settings.apply()
  close()
 )
 actions.add_child(apply)
 v.add_child(actions)
 var note=Label.new();note.text="設定はこの端末に保存されます。";note.add_theme_font_size_override("font_size",18);v.add_child(note);settings_panel.visible=false
 lift_panel=PanelContainer.new();lift_panel.position=Vector2(710,180);lift_panel.size=Vector2(500,650);root.add_child(lift_panel);lift_buttons=VBoxContainer.new();lift_buttons.add_theme_constant_override("separation",12);lift_panel.add_child(lift_buttons);lift_panel.visible=false
# Extend the visual key without invalidating the packed 15-floor geometry atlas.
func draw_map_key()->void:
 var y:=1004.0
 map.draw_line(Vector2(40,132),Vector2(1880,132),Way.EDGE,1)
 map.draw_colored_polygon(PackedVector2Array([Vector2(1206,y-10),Vector2(1198,y+7),Vector2(1214,y+7)]),Color("#ff7564"))
 map.draw_string(game.font,Vector2(1225,y+7),"現在地",HORIZONTAL_ALIGNMENT_LEFT,-1,17,Way.PAPER)
 map.draw_circle(Vector2(1328,y),8,map.ACCENT,false,2,true)
 map.draw_circle(Vector2(1328,y),2.5,map.ACCENT)
 map.draw_string(game.font,Vector2(1344,y+7),"目的地",HORIZONTAL_ALIGNMENT_LEFT,-1,17,Way.PAPER)

func setting_row(parent:Control,caption:String,widget:Control)->void:
 var row:=HBoxContainer.new();parent.add_child(row)
 var label:=Way.caption(caption,20,Way.SECONDARY);label.custom_minimum_size.x=175;row.add_child(label)
 widget.size_flags_horizontal=Control.SIZE_EXPAND_FILL;widget.custom_minimum_size.y=46;row.add_child(widget)

func preference_slider(parent:Control,caption:String,lo:float,hi:float,step:float,value:float)->HSlider:
 var row:=HBoxContainer.new();parent.add_child(row)
 var label:=Label.new();label.text=caption;label.custom_minimum_size.x=175;row.add_child(label)
 var slider:=HSlider.new();slider.min_value=lo;slider.max_value=hi;slider.step=step;slider.value=value;slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(slider)
 var current:=Label.new();current.custom_minimum_size.x=75;row.add_child(current)
 var format_text:=func(v:float):current.text="%.0f°" % v if hi>10. else "%.2f×" % v
 slider.value_changed.connect(format_text);format_text.call(value)
 return slider

func apply_camera_settings()->void:
 game.player.look_sensitivity=settings.look_sensitivity
 game.player.inverted_y=settings.inverted_y
 game.player.camera.fov=settings.field_of_view

func pause_player(value:bool)->void:
 if game.hud!=null:game.hud.visible=not value
 game.player.input_enabled=not value;game.player.reset_motion_state();game.player.set_physics_process(not value);game.elevators.set_physics_process(not value);game.animator.paused=value
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if value else Input.MOUSE_MODE_CAPTURED
func close()->void:
 if overlay=="map" and suspended_world:
  get_viewport().disable_3d=false;suspended_world=false
 overlay="";menu_scrim.hide();map.visible=false;settings_panel.visible=false;lift_panel.visible=false;pause_player(false)
func show_map()->void:
 if overlay=="map":close();return
 close();overlay="map";map.prepare_to_show();map.visible=true;pause_player(true);map.wing_select.grab_focus()
 if not get_viewport().disable_3d:
  suspended_world=true
  get_viewport().disable_3d=true
func show_settings()->void:
 if overlay=="settings":close();return
 close()
 overlay = "settings"
 # Reopening a panel after Escape reflects the applied settings.
 resolution.select(settings.resolution_index)
 caps.select(settings.LIMITS.find(settings.fps_limit))
 vsync.button_pressed = settings.vsync
 graphics.select(settings.graphics_index)
 volume.value = settings.sound_level * 100.0
 look.value=settings.look_sensitivity;fov.value=settings.field_of_view;invert.button_pressed=settings.inverted_y
 menu_scrim.show();settings_panel.show()
 pause_player(true);resume_button.grab_focus();Way.reveal(settings_panel)
func show_lift(index:int)->void:
 close();lift_index=index;overlay="lift";pause_player(true)
 for child in lift_buttons.get_children():child.queue_free()
 var r:Dictionary=game.elevators.records[index];var title=Label.new();title.text=r.data.id+" / 行先を選択";lift_buttons.add_child(title)
 for stop in range(r.data.stops.size()):
  var b=Button.new();b.text=r.data.stops[stop].label;b.pressed.connect(func():close();game.elevators.request(index,stop));lift_buttons.add_child(b)
 var cancel=Button.new();cancel.text="閉じる";cancel.pressed.connect(close);lift_buttons.add_child(cancel);menu_scrim.show();lift_panel.visible=true
func show_pilots()->void:
 if overlay=="pilots":close();return
 close();overlay="pilots";pause_player(true)
 for child in lift_buttons.get_children():child.queue_free()
 var title=Label.new();title.text="代表店舗を確認 / F8で閉じる";lift_buttons.add_child(title)
 var names={"apparel":"アパレル","homeware":"生活雑貨","beauty":"美容・化粧品","book":"書店","electronics":"家電","cafe":"カフェ"}
 for shot:Dictionary in game.read_json("res://source/v12/cameras.json"):
  if not String(shot.id).begins_with("shop-"):continue
  var parts=String(shot.id).split("-");var b=Button.new();b.text=String(names.get(parts[1],parts[1]))+" / "+String(shot.id).trim_prefix("shop-"+parts[1]+"-")
  b.pressed.connect(func():
   game.player.position=game.v3(shot.eye)-Vector3(0,1.57,0);game.player.velocity=Vector3.ZERO;game.player.rotation=Vector3.ZERO;game.player.camera.position=Vector3(0,1.65,0);game.player.camera.look_at(game.v3(shot.look));game.player.reset_physics_interpolation();close())
  lift_buttons.add_child(b)
 var cancel=Button.new();cancel.text="閉じる";cancel.pressed.connect(close);lift_buttons.add_child(cancel);menu_scrim.show();lift_panel.visible=true
func show_amenities()->void:
 if overlay=="amenities":close();return
 close();overlay="amenities";pause_player(true)
 for child in lift_buttons.get_children():child.queue_free()
 var title=Label.new();title.text="v29.2 人物広告・店舗・既存施設 / F9で閉じる";lift_buttons.add_child(title)
 var scroll=ScrollContainer.new();scroll.custom_minimum_size=Vector2(490,335);scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;lift_buttons.add_child(scroll)
 var choices=VBoxContainer.new();choices.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(choices)
 var menu_v27:Array=[]if OS.get_cmdline_user_args().has("--v26-baseline")else game.read_json("res://source/v27/menu-cameras.json")
 var menu_v28:Array=[]if OS.get_cmdline_user_args().has("--v27-baseline")else game.read_json("res://source/v28/menu-cameras.json")
 var menu_v29:Array=game.read_json("res://source/v29/review-cameras.json") if not OS.get_cmdline_user_args().has("--v28-baseline")else[]
 var menu_v291:Array=game.read_json("res://source/v291/review-cameras.json")if not OS.get_cmdline_user_args().has("--v29-baseline")else[]
 var menu_v292:Array=game.read_json("res://source/v292/review-cameras.json")if game.v292_enabled()else[]
 var menu_v293:Array=game.read_json("res://source/v293/review-cameras.json")if game.v293_enabled()else[]
 var menu_v294:Array=game.read_json("res://source/v294/review-cameras.json")if game.v294_enabled()else[]
 for shot:Dictionary in menu_v294+menu_v293+menu_v292+menu_v291+menu_v29+menu_v28+menu_v27+game.read_json("res://source/v26/review-cameras.json")+game.read_json("res://source/v25/review-cameras.json")+game.read_json("res://source/v24/review-cameras.json")+game.read_json("res://source/v22/review-cameras.json")+game.read_json("res://source/v19/menu-cameras.json"):
  if not OS.get_cmdline_user_args().has("--v27-baseline") and shot.id in ["entrance-B","entrance-C"]:continue
  if not OS.get_cmdline_user_args().has("--v26-baseline") and str(shot.id).to_lower().contains("dog") and not str(shot.id).begins_with("C-L3"):continue
  var variant:String="combined"if game.c_open_proposal and game.es_site_proposal else"C"if game.c_open_proposal else"ES"if game.es_site_proposal else"normal"
  if not variant in shot.get("variants",["normal","C","ES","combined"]):continue
  var b=Button.new();b.text=String(shot.id)+" / "+String(shot.get("title",shot.get("store_id",shot.id)))
  b.pressed.connect(func():game.interactive_pose(shot);game.player.velocity=Vector3.ZERO;game.player.reset_physics_interpolation();close());choices.add_child(b)
 var water=Button.new();water.text="水景ランドマーク｜独立設計シーン・屋上未施工";water.pressed.connect(func():game.get_tree().change_scene_to_file("res://Water_landmark_v22.tscn"));choices.add_child(water)
 var label=Label.new();label.text="全館トイレ（60か所）の入口を確認";label.add_theme_font_size_override("font_size",18);lift_buttons.add_child(label)
 var selection=OptionButton.new();var locations:Array=game.read_json("res://source/v13/toilet-locations.json")
 for d:Dictionary in locations:selection.add_item(String(d.id))
 lift_buttons.add_child(selection)
 var go=Button.new();go.text="選択したトイレへ移動";go.pressed.connect(func():game.interactive_pose(locations[selection.selected]);game.player.velocity=Vector3.ZERO;game.player.reset_physics_interpolation();close());lift_buttons.add_child(go)
 var cancel=Button.new();cancel.text="閉じる";cancel.pressed.connect(close);lift_buttons.add_child(cancel);menu_scrim.show();lift_panel.visible=true
