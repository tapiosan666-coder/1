extends Node

# The packager fills this ordered list with the banks shipped beside the executable.
const GAME_DATA: Array[String] = []
const GAME_MAIN_SCENE := "res://main.tscn"

func _ready() -> void:
    call_deferred("start_game")

func start_game() -> void:
    var bootstrap_us := Time.get_ticks_usec()
    var directory := OS.get_executable_path().get_base_dir()
    for bank in GAME_DATA:
        if not ProjectSettings.load_resource_pack(directory.path_join(bank), false):
            push_error("FIND YOURSELF: missing runtime archive " + bank)
            OS.alert("ZIPをすべて展開して、同じフォルダーの FIND_YOURSELF.exe を起動してください。", "ゲームデータが見つかりません")
            get_tree().quit(1)
            return
    var mounted_us := Time.get_ticks_usec()
    print("PORTABLE_ARCHIVES_READY %s mount_ms=%.3f" % [GAME_DATA.size(), (mounted_us - bootstrap_us) / 1000.0])
    var main := ResourceLoader.load(GAME_MAIN_SCENE, "PackedScene") as PackedScene
    var loaded_us := Time.get_ticks_usec()
    if main == null:
        push_error("FIND YOURSELF: main scene could not be loaded")
        get_tree().quit(1)
        return
    var error := get_tree().change_scene_to_packed(main)
    var requested_us := Time.get_ticks_usec()
    if error != OK:
        push_error("FIND YOURSELF: scene handoff failed: " + error_string(error))
        get_tree().quit(1)
        return
    var profile := {
        "build": ProjectSettings.get_setting("application/config/version"),
        "engine_to_bootstrap_us": bootstrap_us,
        "mount_packs_us": mounted_us - bootstrap_us,
        "bank_count": GAME_DATA.size(),
        "load_main_scene_and_dependencies_us": loaded_us - mounted_us,
        "request_scene_change_us": requested_us - loaded_us,
        "engine_to_requested_game_us": requested_us,
    }
    print("PORTABLE_STARTUP_STAGES ", JSON.stringify(profile))
    var location := ProjectSettings.globalize_path("user://performance/v44")
    if DirAccess.make_dir_recursive_absolute(location) == OK:
        var output := FileAccess.open(location.path_join("portable-launch.json"), FileAccess.WRITE)
        if output:
            output.store_line(JSON.stringify(profile))
