extends CanvasLayer
const Rules=preload("res://gameplay_v39_rules.gd")
const Radar=preload("res://gameplay_v39_radar.gd")
const Way=preload("res://interface/wayfinding.gd")
const INK=Way.PAPER
const MINT=Way.ROUTE
const MUTED=Way.SECONDARY
const GOLD=Way.DESTINATION
var mode
var base:Control
var status_box:PanelContainer
var status_line:Label
var status_help:Label
var reticle:Label
var aim_label:Label
var scan_progress:ProgressBar
var radar:Control
var radar_caption:Label
var radar_floor:=0
var shade:ColorRect
var window:PanelContainer
var content:VBoxContainer
var page:="overview"
var group:="装備"
var last_update:=0.
var start_text_time:=0.
var opening_action:Button
var title_label:Label
var station_button:Button
var station_key:=""
func box(bg:Color,edge:Color,margin:int=12)->StyleBoxFlat:
 return Way.surface(bg,margin,edge,2 if margin>0 else 0)
func label(text:String,font_size:int,tint:Color)->Label:
 var n:=Label.new();n.text=text;n.add_theme_font_size_override("font_size",font_size);n.add_theme_color_override("font_color",tint);n.mouse_filter=Control.MOUSE_FILTER_IGNORE;return n
func button(text:String,cb:Callable,main:bool=false)->Button:
 var b:=Button.new();b.text=text;b.custom_minimum_size.y=38;b.focus_mode=Control.FOCUS_ALL;b.pressed.connect(cb)
 var fill:=Color("#295b51") if main else Color("#26393c")
 b.add_theme_stylebox_override("normal",box(fill,Color("#55746a"),7));b.add_theme_stylebox_override("hover",box(fill.lightened(.16),MINT,7));b.add_theme_stylebox_override("pressed",box(fill.darkened(.15),GOLD,7));b.add_theme_font_size_override("font_size",18)
 if main and (text.contains("Enter") or page=="confirm"):opening_action=b
 return b
func setup(controller)->void:
 mode=controller;layer=14
 base=Control.new();base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);base.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(base)
 base.theme=Way.theme(mode.game.font)
 status_box=PanelContainer.new();status_box.mouse_filter=Control.MOUSE_FILTER_IGNORE;status_box.add_theme_stylebox_override("panel",box(Color(.035,.077,.082,.83),Color(.58,.76,.67,.48),10));base.add_child(status_box)
 status_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT);status_box.offset_left=-428;status_box.offset_right=-22;status_box.offset_top=20
 var bar:=VBoxContainer.new();bar.mouse_filter=Control.MOUSE_FILTER_IGNORE;status_box.add_child(bar)
 status_line=label("",19,MINT);status_help=label("",17,INK);bar.add_child(status_line);bar.add_child(status_help)
 reticle=label("·",28,INK);base.add_child(reticle);reticle.set_anchors_and_offsets_preset(Control.PRESET_CENTER);reticle.offset_left=-6;reticle.offset_top=-22;reticle.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 aim_label=label("",18,INK);base.add_child(aim_label);aim_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER);aim_label.offset_left=-305;aim_label.offset_right=305;aim_label.offset_top=27;aim_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 aim_label.add_theme_constant_override("outline_size",5);aim_label.add_theme_color_override("font_outline_color",Color("#182925"))
 scan_progress=ProgressBar.new();scan_progress.show_percentage=false;scan_progress.max_value=1.;scan_progress.add_theme_stylebox_override("fill",box(MINT,MINT,0));scan_progress.add_theme_stylebox_override("background",box(Color("#1d302f"),Color("#516963"),0));base.add_child(scan_progress);scan_progress.set_anchors_and_offsets_preset(Control.PRESET_CENTER);scan_progress.offset_left=-67;scan_progress.offset_right=67;scan_progress.offset_top=57;scan_progress.offset_bottom=62
 radar=Radar.new();radar.mode=mode;radar.mouse_filter=Control.MOUSE_FILTER_IGNORE;base.add_child(radar);radar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT);radar.offset_left=-247;radar.offset_right=-25;radar.offset_top=-265;radar.offset_bottom=-43
 radar_caption=label("",15,MINT);base.add_child(radar_caption);radar_caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT);radar_caption.offset_left=-248;radar_caption.offset_right=-24;radar_caption.offset_top=-42
 shade=ColorRect.new();shade.color=Color(.025,.044,.052,.70);shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);base.add_child(shade)
 window=PanelContainer.new();window.add_theme_stylebox_override("panel",box(Way.INK,Way.DESTINATION,30));shade.add_child(window)
 window.set_anchors_and_offsets_preset(Control.PRESET_CENTER);window.offset_left=-533;window.offset_right=533;window.offset_top=-324;window.offset_bottom=324
 content=VBoxContainer.new();content.add_theme_constant_override("separation",10);window.add_child(content);shade.hide();update_hud()
func sync_travel_marker()->void:
 if not mode.game.ui.map:return
 if not station_button:
  if not mode.active or mode.game.ui.overlay!="map":return
  station_button=button("",func():mode.travel(station_key),true)
  station_button.add_theme_font_size_override("font_size",15)
  mode.game.ui.map.add_child(station_button)
 station_button.hide()
 if not mode.active or mode.game.ui.overlay!="map" or mode.run.won:return
 var m=mode.game.ui.map
 var tag:String=m.wing+"-"+m.floor_label
 for way:Dictionary in mode.layout.destinations:
  if tag!=way.wing+"-"+way.floor:continue
  var player:Vector3=mode.game.player.global_position
  var plan:Vector2=m.world_plan_point()+Vector2(way.p[0]-player.x,way.p[2]-player.z)
  var where:Vector2=m.point([plan.x,plan.y])
  if not m.map_rect.has_point(where):return
  var available:bool=mode.run.can_travel(tag)
  var visited:bool=mode.run.visited.has(tag)
  station_key=tag;station_button.text="◆ 案内地点　"+("移動" if available else "訪問済み" if visited else "未訪問")
  station_button.tooltip_text="店舗 %s 前。実際に訪問し、移動スキルを取得すると利用できます。"%way.store
  station_button.disabled=not available;station_button.modulate=Color.WHITE if available else Color("#e8dac0")
  station_button.position=where+Vector2(-10.,-9.);station_button.show();return
func open(view:String)->void:
 if mode.game.ui.overlay not in ["","identity"]:return
 page="result" if mode.active and mode.run and mode.run.won and view=="overview" else view
 mode.game.ui.overlay="identity";mode.game.ui.pause_player(true);shade.show();refresh();Way.reveal(window);update_hud()
func close()->void:
 if mode.game.ui.overlay=="identity":mode.game.ui.close()
 shade.hide();update_hud()
func handle_key(code:int)->bool:
 match code:
  KEY_ESCAPE,KEY_J,KEY_TAB:close();return true
  KEY_ENTER,KEY_KP_ENTER:
   var focused:=get_viewport().gui_get_focus_owner()
   if focused is BaseButton and window.is_ancestor_of(focused):return false
   if page=="confirm":mode.enter_run(true);return true
   if page=="result":mode.leave_run();return true
   if page=="overview":
    if mode.active:close()
    else:mode.enter_run(false)
    return true
 return false
func paragraph(text:String,size:int=18,tint:Color=MUTED)->void:
 var l:=label(text,size,tint);l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;content.add_child(l)
func action_row()->HBoxContainer:
 var n:=HBoxContainer.new();n.add_theme_constant_override("separation",8);content.add_child(n);return n
func refresh()->void:
 opening_action=null
 for child in content.get_children():content.remove_child(child);child.queue_free()
 var heading:=HBoxContainer.new();content.add_child(heading)
 var head:=label("FIND YOURSELF",15,MINT);head.size_flags_horizontal=Control.SIZE_EXPAND_FILL;heading.add_child(head);heading.add_child(button("閉じる　J / Esc",close))
 var names={"overview":"本当の自分を探す","skills":"スキル","travel":"訪問した案内地点","result":"本当の自分を見つけた","confirm":"新しい探索を始めますか","appearance":"分身の外見"}
 title_label=label(names.get(page,page),39,INK);content.add_child(title_label);Way.line(content)
 if mode.active and not mode.run.won:
  var tabs:=action_row()
  for data:Array in [["overview","探索記録"],["skills","スキル"],["travel","館内移動"]]:
   var key:String=data[0];tabs.add_child(button(data[1],func():open(key),page==key))
 match page:
  "overview":overview()
  "skills":skills()
  "travel":travel()
  "result":
   paragraph("数千の顔のなかで、最後に手持ちスキャナーがあなたと同じ反応を捉えました。",21)
   paragraph("探索時間　%s　　解析済み　%d人　　残りAP　%d"%[duration(mode.elapsed),mode.run.cleared+1,mode.run.ap],22,GOLD)
   var row:=action_row();row.add_child(button("街に戻る　Enter",mode.leave_run,true));row.add_child(button("新しい探索",func():open("confirm")))
  "appearance":appearance_options()
  "confirm":
   paragraph("新しい探索を始めると、現在の探索記録はリセットされます。正解は開始時に再抽選されます。")
   var row:=action_row();row.add_child(button("新しく始める",func():mode.enter_run(true),true));row.add_child(button("戻る",func():open("overview")))
 if is_instance_valid(opening_action):opening_action.grab_focus()
 else:
  var first:=window.find_next_valid_focus()
  if first and window.is_ancestor_of(first):first.grab_focus()

func overview()->void:
 if not mode.active:
  paragraph("A館・B館・C館の15フロアに、同じ顔の人が5,000人います。自分と同じスキャン反応を持つのは、ただ1人。",23,INK)
  paragraph("人に6mまで近づき、体に照準を合わせて左ボタンを2秒間押し続けます。違う人を調べると10 AP。手に入れたAPで、新しい探索方法を解放できます。")
  paragraph("途中で自由散策に戻れます。探索の進行は自動で保存されます。")
  if not mode.pending.is_empty():paragraph("前の記録　 %s　 %d人確認済み"%[duration(mode.pending.get("elapsed",0.)),mode.pending.get("eliminated",[]).size()],18,GOLD)
  elif mode.store.damaged:paragraph("以前の保存データを読み込めませんでした。新しく探索を始められます。",18,GOLD)
  var row:=action_row();row.add_child(button("記録から再開　Enter" if not mode.pending.is_empty() else "探索を始める　Enter",func():mode.enter_run(false),true));row.add_child(button("分身の外見",func():open("appearance")));row.add_child(button("自由に散策",close))
  if not mode.pending.is_empty():row.add_child(button("新しい探索",func():open("confirm")))
 else:
  var run=mode.run
  paragraph("調べた人　%d / 5,000　　　所持 AP　%d　　　探索時間　%s"%[run.cleared,run.ap,duration(mode.elapsed)],22,MINT)
  paragraph("手持ちスキャナーで本人を確認するとクリアです。銃・猫・特殊スキャンでは本物の位置が記録されます。")
  if run.located:
   var area:String=mode.crowd.tags[run.true_id];paragraph("本物の反応　%s館 %s　　近づいて1で手持ちスキャナーに切り替えてください。"%[area.left(1),area.substr(2)],18,GOLD)
  paragraph("1 / 2　装備切替　　 R　再装填　　 Q　ソナー　　 E　連鎖　　 V　範囲\nY　猫へ指示　　 Tab　スキル　　 G　宝箱　　 I　持ち物　　 X　アイテム使用")
  var row:=action_row();row.add_child(button("探索に戻る　Enter",close,true));row.add_child(button("保存して自由散策へ",mode.leave_run))
func scroll_list()->VBoxContainer:
 var scroll:=ScrollContainer.new();scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;scroll.custom_minimum_size.y=126;content.add_child(scroll)
 var l:=VBoxContainer.new();l.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(l);return l
func skills()->void:
 var run=mode.run;paragraph("所持　%d AP"%run.ap,19,GOLD)
 var tabs:=action_row()
 for cat:String in ["装備","猫","移動","特殊"]:
  tabs.add_child(button(cat,func():group=cat;refresh(),group==cat))
 var groups={"装備":["handheld_speed","gun","focus","magazine","reload","range","pierce","burst","trigger"],"猫":["cat","cat_speed","cat_search","cat_range","cat_extra"],"移動":["sonar","travel","sprint","double_jump","slide","air_dash","hook","cart"],"特殊":["pulse","chain","beam","wave","gravity","wide"]}
 var l:=scroll_list()
 for key:String in groups[group]:
  var s:Dictionary=Rules.SKILLS[key];var row:=HBoxContainer.new();l.add_child(row)
  var item:=label("%s　%d/%d\n%s"%[s.name,run.upgrades[key],s.max,s.detail],18,INK);item.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(item)
  var reason:String=run.purchase_reason(key)
  var b:=button("%d AP で取得"%run.price(key) if reason.is_empty() else reason,func():mode.unlock(key),reason.is_empty())
  b.disabled=not reason.is_empty();row.add_child(b)
func travel()->void:
 paragraph("各階の案内地点に近づくと記録されます。移動には100 APの「ファストトラベル」が必要です。",16)
 var l:=scroll_list()
 for way in mode.layout.destinations:
  var tag:String=way.wing+"-"+way.floor;var visited:bool=mode.run.visited.has(tag)
  var b:=button("%s館 %s　%s 前　 │　%s"%[way.wing,way.floor,way.store,"訪問済み" if visited else "未訪問"],func():mode.travel(tag))
  b.disabled=not mode.run.can_travel(tag);l.add_child(b)
func duration(value:float)->String:return "%d:%02d"%[floori(value/60.),int(value)%60]
func update_hud()->void:
 if not mode or not mode.game.ui:return
 sync_travel_marker()
 var free:bool=mode.game.ui.overlay.is_empty()
 status_box.visible=free;reticle.visible=mode.active and free;aim_label.visible=reticle.visible;scan_progress.visible=reticle.visible and mode.charge_ratio>0.
 radar.visible=mode.active and mode.snap_left>0. and free;radar_caption.visible=radar.visible
 if radar.visible:
  radar.dial_floor=radar_floor;radar.refresh()
  radar_caption.text=("全域 "+["B1","1F","2F","3F","RF"][radar_floor+1]+"　[ / ] 切替" if mode.snap_radius==0. else "ソナー　周囲 %dm"%mode.snap_radius)+"　%.1fs"%mode.snap_left
 if not mode.active:
  status_line.text="捜索手帳　 J";status_help.text="本当の自分を探す" if mode.pending.is_empty() else "保存した探索を再開";return
 var run=mode.run
 status_line.text="%s　｜　%d AP"%["スキャン銃　%d / %d"%[mode.ammo,run.magazine_size()] if mode.gun_equipped else "手持ちスキャナー",run.ap]
 status_help.text=mode.notice if mode.notice_left>0. else "%d / 5,000人　　J 探索記録　 Tab スキル"%run.cleared
 reticle.modulate=MINT if mode.aim_target>=0 else INK
 var prompt:=""
 if mode.reload_left>0.:prompt="再装填中"
 elif mode.aim_target>=0:prompt="解析中" if mode.charge_ratio>0 else "左ボタンでスキャン" if mode.gun_equipped else "左ボタン長押しで解析"
 elif run.located:
  var delta:Vector3=mode.person_position(run.true_id)-mode.game.player.position;var camera_dir:=Vector2(-mode.game.player.global_basis.z.x,-mode.game.player.global_basis.z.z)
  var tilt:=camera_dir.angle_to(Vector2(delta.x,delta.z));var arrow:="↑" if absf(tilt)<.5 else "↓" if absf(tilt)>2.4 else "→" if tilt>0 else "←"
  prompt="%s　本物の反応　%dm　%s"%( [arrow,roundi(delta.length()),"上階" if delta.y>3. else "下階" if delta.y< -3. else "同じ階"] )
 aim_label.text=prompt;scan_progress.value=mode.charge_ratio
func _process(dt:float)->void:
 last_update+=dt
 if last_update>=.1:last_update=0.;update_hud()

func appearance_options()->void:
 paragraph("選んだ顔立ちを、探索対象の全員に適用します。")
 if not mode.load_layout():return
 mode.update_appearance()
 var layout_row:=action_row()
 var portrait=preload("res://gameplay_v39_preview.gd").new()
 layout_row.add_child(portrait)
 portrait.prepare(mode.crowd.near_mesh,mode.crowd.material)
 var controls:=VBoxContainer.new()
 controls.size_flags_vertical=Control.SIZE_SHRINK_CENTER
 controls.add_theme_constant_override("separation",16)
 layout_row.add_child(controls)
 for data:Array in [["skin","肌色",["小麦色","褐色","明るめ"]],["hair","髪色",["墨色","栗色","淡い茶"]],["width","顔幅",["細め","標準","広め"]]]:
  var row:=HBoxContainer.new();row.add_theme_constant_override("separation",8);controls.add_child(row);row.add_child(label(data[1],18,INK))
  var key:String=data[0]
  for i in 3:
   var option:int=i
   row.add_child(button(data[2][i],func():mode.appearance[key]=option;mode.update_appearance();refresh(),int(mode.appearance.get(key,0))==i))
 action_row().add_child(button("設定して戻る",func():open("overview"),true))
