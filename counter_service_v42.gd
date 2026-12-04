extends Node3D
## One shared strip per nearby occupied tea counter, fixed to the lip of its physical cup.
const VISIBLE_CUPS := 4
const CATALOG := "res://assets/v42/soundscape/tea.json"
var game
var day
var districts:Node
var counters:Array=[]
var wisps:Array[MeshInstance3D]=[]
var timer:=0.
var last_active:=0

func setup(owner_game,daily)->void:
 name="TeaService"
 game=owner_game
 day=daily
 counters=game.read_json(CATALOG)
 for row:Dictionary in counters:row.p=game.v3(row.p)
 # Headless sessions still evaluate the service schedule for positional audio.
 if RenderingServer.get_video_adapter_name().is_empty():return
 var fabric:=ShaderMaterial.new()
 fabric.shader=preload("res://assets/v42/soundscape/cup_vapour.gdshader")
 var strip:=QuadMesh.new()
 strip.size=Vector2(.225,.35)
 strip.center_offset=Vector3(0.,.175,0.)
 strip.material=fabric
 for i in VISIBLE_CUPS:
  var wisp:=MeshInstance3D.new()
  wisp.mesh=strip
  wisp.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  wisp.extra_cull_margin=.40
  wisp.hide()
  add_child(wisp)
  wisps.append(wisp)

func _process(dt:float)->void:
 timer-=dt
 if timer>0.:return
 timer=.23
 if not is_instance_valid(game.player):return
 if not is_instance_valid(districts):
  districts=game.find_child("V37_Districts",true,false)
  if not districts:return
 var eye:Vector3=game.player.global_position
 var available:Array=[]
 for row:Dictionary in counters:
  var p:Vector3=row.p
  var distance:=eye.distance_squared_to(p)
  if absf(eye.y+1.-p.y)>2.8 or distance>225. or not districts.live.has(row.chunk):continue
  var phase:float=day.serving_phase(row.phase)
  var steam:=smoothstep(.0,2.,phase)*(1.-smoothstep(11.,31.,phase))
  if steam>.01:available.append([distance,p,steam,float(row.phase)])
 available.sort()
 last_active=mini(VISIBLE_CUPS,available.size())
 for i in wisps.size():
  var wisp:=wisps[i]
  wisp.visible=i<last_active
  if not wisp.visible:continue
  wisp.position=available[i][1]
  wisp.set_instance_shader_parameter("brewing",available[i][2])
  wisp.set_instance_shader_parameter("offset_seconds",available[i][3])
