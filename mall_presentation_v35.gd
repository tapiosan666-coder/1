extends Node

const Way = preload("res://interface/wayfinding.gd")
var arrival: VBoxContainer
var arrival_fade: Tween
var announcement: Label
var guide_panel: PanelContainer
const LOCATION_CHECK_MS := 1200
const CONTROLS := "J  本当の自分を探す    WASD  移動    Shift  速歩    F  扉・EV    M  館内マップ    Esc  設定\nF1  A館    F2  B館    F3  C館    H  操作ガイド    F9  性能表示"

var game: Node3D
var controls: Label
var last_check: int = -LOCATION_CHECK_MS
var label: String = "A館  1F"
var controls_until: int
var journal := preload("res://shop_journal_v37.gd").new()
var last_visit_tick := 0
var pin_caption := ""
var pin_id := ""

func setup(g: Node3D) -> void:
	game = g
	name = "MallPresentation"
	journal.setup(game)
	game.ui.map.journal = journal
	last_visit_tick = Time.get_ticks_msec()
	var hud: Label = game.hud
	hud.position = Vector2(28, 25)
	hud.add_theme_font_size_override("font_size", 21)
	hud.add_theme_stylebox_override("normal", card_style())
	hud.add_theme_color_override("font_color", Color("#f5f4ea"))
	for child in hud.get_parent().get_children():
		if child is Label and child != hud:
			controls = child
			break
	if controls != null:
		controls.position = Vector2(28, 956)
		controls.add_theme_font_size_override("font_size", 18)
		controls.add_theme_color_override("font_color", Color("#f5f4ea"))
		controls.add_theme_stylebox_override("normal", card_style())
	build_guidance(hud)
	show_controls(0)
	refresh()

func card_style() -> StyleBoxFlat:
	return Way.surface(Color(.038,.080,.105,.93),15,Way.ROUTE,3)

func build_guidance(hud:Label)->void:
	var layer:=hud.get_parent()
	announcement=Way.caption("",21)
	layer.add_child(announcement)
	announcement.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	announcement.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	announcement.offset_left=-368;announcement.offset_right=368;announcement.offset_top=30
	announcement.add_theme_stylebox_override("normal",Way.surface(Way.INK,13,Way.DESTINATION,3))
	announcement.hide()
	guide_panel=PanelContainer.new();guide_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	layer.add_child(guide_panel)
	guide_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	guide_panel.offset_left=30;guide_panel.offset_right=545;guide_panel.offset_bottom=-32;guide_panel.offset_top=-256
	guide_panel.add_theme_stylebox_override("panel",Way.surface(Color(.045,.09,.12,.95),20,Way.ROUTE,3))
	var column:=VBoxContainer.new();guide_panel.add_child(column)
	column.add_child(Way.caption("操作ガイド",24))
	Way.line(column)
	for pair:Array in [["WASD   /   Shift","移動   /   速歩"],["F   /   M","扉・エレベーター   /   館内マップ"],["J   /   Esc","捜索手帳   /   散策メニュー"],["F1 · F2 · F3   /   F9","A・B・C館へ移動   /   性能表示"]]:
		var row:=HBoxContainer.new();column.add_child(row)
		var key:=Way.caption(pair[0],17,Way.ROUTE);key.custom_minimum_size.x=180;row.add_child(key)
		row.add_child(Way.caption(pair[1],18))
	guide_panel.hide()

func start_arrival()->void:
	if not is_instance_valid(controls):return
	arrival=VBoxContainer.new()
	arrival.mouse_filter=Control.MOUSE_FILTER_IGNORE
	controls.get_parent().add_child(arrival)
	arrival.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	arrival.offset_left=56;arrival.offset_top=35
	for item:Array in [["FIND YOURSELF",58,Way.PAPER],[label,24,Way.ROUTE]]:
		var title:=Way.caption(item[0],item[1],item[2])
		title.add_theme_constant_override("outline_size",6)
		title.add_theme_color_override("font_outline_color",Way.INK)
		arrival.add_child(title)
	arrival_fade=create_tween()
	arrival_fade.tween_interval(3.5)
	arrival_fade.tween_property(arrival,"modulate:a",0.,.3)
	arrival_fade.tween_callback(finish_arrival)

func finish_arrival()->void:
	if is_instance_valid(arrival):
		if arrival_fade and arrival_fade.is_valid():arrival_fade.kill()
		arrival.hide();arrival.queue_free();arrival=null

func show_controls(duration: int = 12000) -> void:
	controls_until = Time.get_ticks_msec() + duration
	if is_instance_valid(guide_panel):refresh()

func refresh() -> void:
	var now := Time.get_ticks_msec()
	var hud: Label = game.hud
	var map_screen = game.ui.map
	if now-last_visit_tick>=350:
		var seconds:=minf((now-last_visit_tick)*.001,.6)
		last_visit_tick=now
		if game.ui.overlay.is_empty() and game.player.input_enabled:
			journal.sample(game.player.global_position,seconds)
	var selected_id := "" if map_screen.pinned.is_empty() else str(map_screen.pinned.item.id)
	if now - last_check >= LOCATION_CHECK_MS or selected_id != pin_id:
		pin_id = selected_id
		last_check = now
		var location: Dictionary = map_screen.floor_at(map_screen.world_plan_point(), game.player.global_position.y)
		if not location.is_empty():
			label = map_screen.floor_title(location)
		pin_caption = map_screen.pin_walking_caption(location, map_screen.world_plan_point(), game.player.global_position.y)
	var exploring:bool=game.ui.overlay.is_empty() and hud.visible
	if is_instance_valid(arrival) and not exploring:finish_arrival()
	if controls != null:
		var expanded := now < controls_until
		guide_panel.visible = expanded and exploring
		controls.position.y = 1008
		controls.text = "M  館内マップ     J  捜索手帳     H  操作"
		controls.visible = exploring and not expanded
	announcement.visible=exploring and game.notice_seconds>0.0 and not game.interaction_notice.is_empty()
	if announcement.visible:announcement.text=game.interaction_notice
	var message := label
	if not journal.current_caption.is_empty():
		message += "\n"+journal.current_caption
	if not pin_caption.is_empty():
		message += "\n" + pin_caption
	if game.player.belt_id != "":
		message += "   エスカレーター"
	if game.developer_mode():
		var point: Vector3 = game.player.global_position
		message += "\n%.1f / %.2f / %.1f m   FPS %d" % [point.x, point.y, point.z, Engine.get_frames_per_second()]
	if hud.text != message: hud.text = message
