extends Node3D
## Emitters follow authored equipment. Voices are shared and kept quiet behind walls or on another floor.
var game
var emitters:Array=[]
var voices:Array[AudioStreamPlayer3D]=[]
var sources:Dictionary={}
var active:Dictionary={}
var timer:=0.
var last:=Vector3.INF
var gain:=-1.

func setup(g)->void:
 name="ShopAndTransportAudio";game=g
 for row:Dictionary in game.manifest.escalators:
  var c:Vector3=game.v3(row.c);var dir:=Vector3(row.u[0],0,row.u[1])
  var motor:=Vector3(c.x,row.high_y+.18,c.z)+dir*float(row.run_m)*.42
  emitters.append([motor,"belt-drive",11.5,str(row.id)])
 for outlet:Array in game.read_json("res://source/v39field/shop-emitters.json"):
  emitters.append([Vector3(outlet[1],outlet[3],outlet[2]),str(outlet[4]),8.8,str(outlet[0])])
 for key in ["belt-drive","coffee-counter","cold-case"]:
  var clip:AudioStreamOggVorbis=load("res://assets/v39field/"+key+".ogg")
  if clip!=null:
   clip.loop=true;sources[key]=clip
 for i in 3:
  var speaker:=AudioStreamPlayer3D.new()
  speaker.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
  speaker.unit_size=1.8;speaker.max_db=-4.;speaker.attenuation_filter_cutoff_hz=5200;speaker.attenuation_filter_db=-12
  add_child(speaker);voices.append(speaker)

func _physics_process(dt:float)->void:
 if game==null or game.ui==null:return
 timer-=dt
 if timer>0.:return
 timer=.45
 var here:Vector3=game.player.global_position
 var volume:float=game.ui.settings.sound_level if game.ui.overlay=="" else 0.
 if gain==volume and here.distance_squared_to(last)<.6:return
 last=here;gain=volume
 var options:Array=[]
 for row:Array in emitters:
  if not sources.has(row[1]):continue
  var p:Vector3=row[0];var d:=p.distance_squared_to(here)
  if volume>.001 and absf(p.y-here.y)<3.1 and d<float(row[2])*float(row[2]):options.append([d,row])
 options.sort_custom(func(a,b):return a[0]<b[0])
 var selected:Dictionary={}
 for i in mini(options.size(),voices.size()):
  var row:Array=options[i][1];selected[row[3]]=row
 for key in active.keys():
  if not selected.has(key):
   active[key].stop();active.erase(key)
 for key:String in selected:
  var row:Array=selected[key]
  var speaker:AudioStreamPlayer3D=active.get(key)
  var ongoing:=speaker!=null
  if not ongoing:
   for v in voices:
    if v not in active.values():speaker=v;break
   if speaker==null:continue
   active[key]=speaker;speaker.stream=sources[row[1]];speaker.position=row[0];speaker.max_distance=row[2]
  var ray:=PhysicsRayQueryParameters3D.create(here+Vector3.UP*1.54,speaker.position,1,[game.player.get_rid()])
  var hit:Dictionary=game.get_world_3d().direct_space_state.intersect_ray(ray)
  var muffled:=not hit.is_empty() and speaker.position.distance_to(Vector3(hit.get("position",speaker.position)))>.48
  speaker.volume_db=linear_to_db(maxf(.0001,volume))-(15. if muffled else 4.)
  if not ongoing:speaker.play(fmod(float(posmod(key.hash(),300))*.13,speaker.stream.get_length()))

func _exit_tree()->void:
 for speaker in voices:
  if is_instance_valid(speaker):speaker.stop();speaker.stream=null
