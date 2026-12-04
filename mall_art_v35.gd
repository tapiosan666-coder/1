extends Node3D

const LOCAL_DESIGNS := [
	preload("res://commons_v36.gd"),
	preload("res://parking_v36.gd"),
	preload("res://wall_editions_v36.gd"),
	preload("res://a_west_gallery_v35.gd"),
	preload("res://store_studios_v36.gd"),
	preload("res://b_gallery_v35.gd"),
	preload("res://c_promenade_v35.gd"),
	preload("res://district_stream_v37.gd"),
]
var designers: Array[Node] = []
var game_root:Node3D
var arrival_peaks:Dictionary={}

func setup(game: Node3D) -> void:
	name = "V35_Mall_Art"
	game_root=game
	var timings:Dictionary={}
	for script: Script in LOCAL_DESIGNS:
		var started:=Time.get_ticks_usec()
		var design: Node = script.new()
		add_child(design)
		design.setup(game)
		design.set_process(false)
		designers.append(design)
		timings[script.resource_path.get_file()]=(Time.get_ticks_usec()-started)/1000.
	var runtime:=game.get_node_or_null("V30_Runtime")
	if runtime!=null:runtime.stats["public_design_setup_ms"]=timings

func update_near() -> void:
	for design in designers:
		design.update_near()
	var facade:=game_root.get_node_or_null("PublicArchitectureV39")
	if facade!=null:facade.update_near()


func prepare_arrival(point: Vector3, deadline_usec: int) -> bool:
	# Begin with the interior districts and their real collision shapes. Designers
	# retain the source installation until update_near() sees the new player pose.
	var ready:=true
	for index in range(designers.size()-1,-1,-1):
		var design:=designers[index]
		if design.has_method("prepare_arrival"):
			var started:=Time.get_ticks_usec()
			if not design.prepare_arrival(point,deadline_usec):ready=false
			var key:String=design.get_script().resource_path.get_file()
			arrival_peaks[key]=maxf(float(arrival_peaks.get(key,0.)),(Time.get_ticks_usec()-started)*.001)
		if Time.get_ticks_usec()>=deadline_usec:return false
	var facade:=game_root.get_node_or_null("PublicArchitectureV39")
	if facade!=null and not facade.prepare_arrival(point,deadline_usec):ready=false
	return ready

func _process(_delta:float)->void:
	if is_instance_valid(game_root) and is_instance_valid(game_root.player):
		prepare_arrival(game_root.player.position,Time.get_ticks_usec()+1800)

func commit_arrival(point:Vector3)->void:
	var galleries:=game_root.get_node_or_null("V34_Mall_Art/GalleryTiles")
	if galleries!=null:galleries.publish_at(point)
	update_near()
	for design in designers:design.set_process(true)
	set_process(false)
