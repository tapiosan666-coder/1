extends Node

const CLIP_COUNT := 5
const WALK_STEP_METRES := 0.84
const RUN_STEP_METRES := 2.12
const OUTSIDE_HEIGHT := 15.9

var game: Node3D
var interior: AudioStreamPlayer
var courtyard: AudioStreamPlayer
var footstep: AudioStreamPlayer
var steps: AudioStreamPlaybackPolyphonic
var last_gain := -1.0
var last_mix := -1.0
var tile_clips: Array[AudioStream] = []
var paving_clips: Array[AudioStream] = []
var bridge_clips: Array[AudioStream] = []
var spans: Array = []
var on_span := false
var step_phase := 0.0
var sequence: int = 0
var mix: float = 0.0
var outdoors: bool = false
var zone_cooldown: float = 0.0
var zone_position := Vector3.INF

func setup(g: Node3D) -> void:
	game = g
	name = "MallSound"
	process_mode = Node.PROCESS_MODE_ALWAYS
	interior = make_player("Mall interior", "res://assets/v35/sound/interior.ogg")
	courtyard = make_player("Open courtyard", "res://assets/v35/sound/court.ogg")
	footstep = make_player("Footsteps", "")
	var step_bus := AudioStreamPolyphonic.new()
	step_bus.polyphony = 2
	footstep.stream = step_bus
	for index in CLIP_COUNT:
		tile_clips.append(load("res://assets/v35/sound/tile_%d.wav" % index))
		paving_clips.append(load("res://assets/v35/sound/paving_%d.wav" % index))
	spans = game.read_json("res://assets/v44/acoustics/bridges.json")
	for index in CLIP_COUNT:
		bridge_clips.append(load("res://assets/v44/acoustics/span-step-%d.res" % index))
	zone_position = game.player.global_position
	outdoors = is_outdoor(zone_position)
	on_span = on_bridge(zone_position)
	mix = 1.0 if outdoors else 0.0
	apply_mix()
	interior.play()
	courtyard.play()
	footstep.play()
	steps = footstep.get_stream_playback() as AudioStreamPlaybackPolyphonic

func make_player(label: String, path: String) -> AudioStreamPlayer:
	var audio := AudioStreamPlayer.new()
	audio.name = label
	if not path.is_empty():
		var loop := load(path) as AudioStreamOggVorbis
		loop.loop = true
		audio.stream = loop
	add_child(audio)
	return audio

func is_outdoor(point: Vector3) -> bool:
	if point.y < -1.0 or (point.z >= -183.0 and point.y <= OUTSIDE_HEIGHT):
		return false
	var map_screen = game.ui.map
	var position_2d := Vector2(point.x - 429.0, point.z + 46.0)
	var floor: Dictionary = map_screen.floor_at(position_2d, point.y)
	for room: Dictionary in floor.get("items", []):
		if room.kind in ["店舗", "トイレ", "EV", "階段"] and map_screen.covers(position_2d, room.geometry):
			return false
	return true

func on_bridge(point: Vector3) -> bool:
	for span: Dictionary in spans:
		if absf(point.y-float(span.floor)) < 1.1 and absf(point.x-float(span.center[0])) < float(span.half[0]) and absf(point.z-float(span.center[1])) < float(span.half[1]):
			return true
	return false

func apply_mix() -> void:
	var gain: float = game.ui.settings.sound_level
	if gain == last_gain and mix == last_mix:
		return
	# A Godot 4.6.3 live player volume write publishes a new routing snapshot.
	# Serialize actual changes with the audio driver before it mixes either bed.
	AudioServer.lock()
	interior.volume_db = linear_to_db(maxf(0.0001, gain * (1.0 - mix) * 0.31))
	courtyard.volume_db = linear_to_db(maxf(0.0001, gain * mix * 0.32))
	if gain != last_gain:
		footstep.volume_db = linear_to_db(maxf(0.0001, gain * 0.46))
	AudioServer.unlock()
	last_gain = gain
	last_mix = mix

func _physics_process(delta: float) -> void:
	if game == null:
		return
	var player = game.player
	var point: Vector3 = player.global_position
	zone_cooldown -= delta
	if zone_cooldown <= 0.0 and point.distance_squared_to(zone_position) > .04:
		zone_cooldown = 0.33
		zone_position = point
		outdoors = is_outdoor(point)
		on_span = on_bridge(point)
	mix = move_toward(mix, 1.0 if outdoors else 0.0, delta * 1.2)
	apply_mix()
	if player.foot_travel <= 0.0001:
		step_phase = 0.0
		return
	var running := inverse_lerp(float(player.WALK_SPEED), float(player.SPRINT_SPEED), float(player.travel_speed))
	var step_length := lerpf(WALK_STEP_METRES, RUN_STEP_METRES, clampf(running, 0.0, 1.0))
	step_phase += float(player.foot_travel) / step_length
	if step_phase < 1.0:
		return
	step_phase = fmod(step_phase, 1.0)
	var surface: Array[AudioStream] = bridge_clips if on_span else (paving_clips if outdoors else tile_clips)
	var clip := surface[sequence % CLIP_COUNT]
	var pitch: float = [0.98, 1.03, 0.95, 1.04, 1.0][sequence % CLIP_COUNT]
	sequence += 1
	if game.ui.settings.sound_level > 0.0 and steps != null:
		steps.play_stream(clip, 0.0, 0.0, pitch)
