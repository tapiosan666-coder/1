extends SceneTree
## Run with Godot --headless --path . --script res://authoring/interface/verify_controls.gd.
## The test only opens menus and reads state. It never begins or saves a hunt.

var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func press(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		root.push_input(event, true)

func expect(value: bool, message: String) -> void:
	if not value:
		failures.append(message)
		push_error(message)

func run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not is_instance_valid(game.identity_game) or not game.identity_game.ready_game:
		await process_frame
	var ui = game.ui
	press(KEY_ESCAPE)
	expect(ui.overlay == "settings" and root.gui_get_focus_owner() == ui.resume_button, "Esc should focus resume")
	press(KEY_ENTER)
	await process_frame
	expect(ui.overlay == "" and game.player.input_enabled, "Enter should resume from settings")
	press(KEY_M)
	expect(ui.overlay == "map" and root.disable_3d and not game.player.input_enabled, "Map should suspend 3D and walking")
	press(KEY_ESCAPE)
	expect(ui.overlay == "" and not root.disable_3d and game.player.input_enabled, "Escape should restore the world")
	press(KEY_J)
	expect(ui.overlay == "identity" and game.identity_game.journal.window.is_ancestor_of(root.gui_get_focus_owner()), "Journal should focus a visible action")
	press(KEY_ESCAPE)
	expect(ui.overlay == "" and game.player.input_enabled, "Closing journal should restore walking")
	for size: Vector2i in [Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]:
		root.size = size
		press(KEY_ESCAPE)
		await process_frame
		expect(root.get_visible_rect().encloses(ui.settings_panel.get_global_rect()), "Settings outside window at %s" % size)
		press(KEY_ESCAPE)
	print("UI controls and layout: ", "PASS" if failures.is_empty() else failures)
	game.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)
