extends Node3D
## Physical emitters belong to counters, shop doors, motors and meeting places.
## Only the local grid is searched; a departing voice keeps its playback while it fades.
const Loader := preload("res://resource_queue_v40.gd")
const DIRECTORY := "res://assets/v42/soundscape/"
const CELL := 32.0
const MIX_BUS := "MallThroughWall"
const AUDIBLE := 3
var game
var grid := {}
var players: Array[AudioStreamPlayer3D] = []
var assignment := {}
var amplitudes := {}
var targets := {}
var clips := {}
var requested := {}
var unavailable := {}
var sampled := {}
var timer := 0.0
var sound_gate := -1.0
var source_count := 0
var day: Node

func setup(owner_game) -> void:
 name = "ShopAndTransportAudio"
 game = owner_game
 day = game.get_node_or_null("MallDayV42")
 if AudioServer.get_bus_index(MIX_BUS) < 0:
  AudioServer.add_bus()
  var bus := AudioServer.bus_count-1
  AudioServer.set_bus_name(bus,MIX_BUS)
  var filter := AudioEffectLowPassFilter.new()
  filter.cutoff_hz = 1350.0
  AudioServer.add_bus_effect(bus,filter)
 for item: Dictionary in game.read_json(DIRECTORY+"sources.json"):
  item.p = game.v3(item.p)
  if item.has("door"): item.door = game.v3(item.door)
  register(item)
 for service: Dictionary in game.read_json("res://assets/v42/soundscape/tea.json"):
  register({"p":game.v3(service.p),"clip":"springwater","r":6.5,"id":service.id,"phase":service.phase,"chunk":service.chunk})
 for row: Dictionary in game.manifest.escalators:
  var c: Vector3 = game.v3(row.c)
  var axis := Vector3(row.u[0],0.0,row.u[1])
  var motor := Vector3(c.x,row.high_y+.18,c.z)+axis*float(row.run_m)*.42
  register({"p":motor,"clip":"belt-drive","r":11.5,"id":row.id})
 for i in AUDIBLE*2:
  var player := AudioStreamPlayer3D.new()
  player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
  player.unit_size = 3.4
  player.max_db = -3
  player.attenuation_filter_cutoff_hz = 6900
  add_child(player)
  players.append(player)

func register(row: Dictionary) -> void:
 var cell := cell_at(row.p)
 if not grid.has(cell): grid[cell] = []
 grid[cell].append(row)
 source_count += 1

func cell_at(point: Vector3) -> Vector2i:
 return Vector2i(floori(point.x/CELL),floori(point.z/CELL))

func clip_for(key: String) -> AudioStream:
 if clips.has(key): return clips[key]
 if unavailable.has(key): return null
 if requested.has(key):return null
 var path := DIRECTORY+key+".ogg" if key!="belt-drive" else "res://assets/v39field/belt-drive.ogg"
 if Loader.request(path,"AudioStream") != OK:
  unavailable[key]=true
  return null
 requested[key]=path
 return null

func finish_reads()->void:
 for key:String in requested.keys():
  var path:String=requested[key]
  var status:=Loader.status(path)
  if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
  requested.erase(key)
  if status==ResourceLoader.THREAD_LOAD_LOADED:
   var clip:=Loader.take(path) as AudioStreamOggVorbis
   if clip!=null:
    clip.loop=key!="clock-song"
    clips[key]=clip
    continue
  unavailable[key]=true

func blocked(start: Vector3, finish: Vector3) -> bool:
 if start.distance_squared_to(finish)<.36: return false
 var ray := PhysicsRayQueryParameters3D.create(start,finish,1,[game.player.get_rid()])
 var hit := get_world_3d().direct_space_state.intersect_ray(ray)
 return not hit.is_empty() and Vector3(hit.position).distance_squared_to(finish)>.36

func rank_candidates(eye: Vector3) -> Array:
 var options := []
 var origin := cell_at(eye)
 for dx in range(-1,2):
  for dz in range(-1,2):
   for row: Dictionary in grid.get(origin+Vector2i(dx,dz),[]):
    var p: Vector3 = row.p
    if absf(eye.y-p.y)> (11.0 if row.get("atrium",false) else 3.25): continue
    var distance := eye.distance_to(p)
    if distance>=float(row.r): continue
    if row.clip=="public-tables" and is_instance_valid(game.shoppers_v18) and not game.shoppers_v18.enabled:continue
    if row.has("phase"):
     if not day or day.serving_phase(row.phase)>3.5:continue
     var tea=day.get_node("TeaService")
     if not is_instance_valid(tea.districts) or not tea.districts.live.has(row.chunk):continue
    if row.get("event","")=="fair" and not game.get_node("V30_Runtime").fair_enabled: continue
    if row.get("event","")=="clock" and (not day or not day.clock_performing()): continue
    options.append([distance/float(row.r),row])
 options.sort_custom(func(a,b):return a[0]<b[0])
 return options

func refresh(eye: Vector3, gain: float) -> void:
 if not requested.is_empty():finish_reads()
 sampled.clear()
 targets.clear()
 if gain<.001: return
 var options := rank_candidates(eye)
 var final := []
 # A close shop on the other side of a wall must not drown out activity in the same room.
 for i in mini(options.size(),10):
  var row: Dictionary = options[i][1]
  var p: Vector3 = row.p
  var muffled := blocked(eye,p)
  var route := "wall" if muffled else "direct"
  var weight := .085 if muffled else 1.0
  if muffled and row.has("door"):
   var door: Vector3 = row.door
   var length := eye.distance_to(door)+door.distance_to(p)
   if length<row.r*1.45 and not blocked(eye,door) and not blocked(door,p):
    p = door
    weight = clampf(.74-length/(row.r*3.1),.27,.68)
    route = "door"
    muffled = false
  var id: String = row.id
  var score: float = (1.0-options[i][0])*weight + (.050 if assignment.has(id) else 0.)
  if row.get("event","")=="clock" and not muffled: score+=1.
  final.append([score,id,row,p,muffled,weight,route])
 final.sort_custom(func(a,b):return a[0]>b[0])
 var count := 0
 for candidate: Array in final:
  if count >= AUDIBLE: break
  var id: String = candidate[1]
  var row: Dictionary = candidate[2]
  var key: String = row.clip
  var stream := clip_for(key)
  if stream == null: continue
  var speaker: AudioStreamPlayer3D = assignment.get(id)
  if speaker==null:
   for available in players:
    if not available.playing and not amplitudes.has(available):
     speaker=available
     break
   if speaker==null: continue
   assignment[id]=speaker
   amplitudes[speaker]=0.0
   speaker.stream=stream
   speaker.volume_db=-80.
   speaker.max_distance=row.r
   var offset := fmod(float(posmod(id.hash(),3169))*.037+Time.get_ticks_msec()*.001,stream.get_length())
   if key=="clock-song": offset=day.clock_phase()
   speaker.play(offset)
  speaker.position=candidate[3]
  var bus: StringName = MIX_BUS if candidate[4] else "Master"
  if speaker.bus!=bus: speaker.bus=bus
  targets[speaker]=gain*float(candidate[5])*.67
  sampled[id]={"clip":key,"path":candidate[6],"distance_m":snappedf(eye.distance_to(row.p),.01),"target_gain":snappedf(targets[speaker],.001)}
  count+=1

func _physics_process(dt: float) -> void:
 if not is_instance_valid(game) or not is_instance_valid(game.player) or game.ui==null: return
 var gain: float=game.ui.settings.sound_level if game.ui.overlay=="" else 0.
 timer-=dt
 if timer<=0 or absf(gain-sound_gate)>.001:
  timer=.28
  sound_gate=gain
  refresh(game.player.global_position+Vector3.UP*1.48,gain)
 for id: String in assignment.keys():
  var speaker: AudioStreamPlayer3D=assignment[id]
  var target: float=targets.get(speaker,0.)
  var current := move_toward(float(amplitudes[speaker]),target,dt*(2.0 if target>0 else 1.1))
  if current==0.0 and target==0.0:
   speaker.stop()
   speaker.stream=null
   assignment.erase(id)
   amplitudes.erase(speaker)
  elif absf(current-float(amplitudes[speaker]))>.00001:
   amplitudes[speaker]=current
   speaker.volume_db=linear_to_db(maxf(current,.0001))

func diagnostics() -> Dictionary:
 return {"source_count":source_count,"playing":sampled.duplicate(true),"pooled":players.size(),"loaded_clips":clips.size(),"missing":unavailable.keys()}

func _exit_tree() -> void:
 for path:String in requested.values():Loader.abandon(path)
 for voice in players:
  if is_instance_valid(voice):
   voice.stop()
   voice.stream=null
