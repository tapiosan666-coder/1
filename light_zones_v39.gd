extends Node3D
## Diffuse light borrowed from the skylight openings, with measured indoor/outdoor eye adaptation.
var game
var environment:Environment
var eyes:=0.0
var target_eyes:=0.0
var timer:=0.0
var previous:=Vector3.INF
var portals:Array=[]
var lights:Array[OmniLight3D]=[]

func setup(owner_game)->void:
 name="AtriumDaylight"
 game=owner_game
 environment=get_world_3d().environment
 if environment==null:return
 portals=game.read_json("res://source/v39field/skylights.json")
 for i in 3:
  var light:=OmniLight3D.new()
  light.shadow_enabled=false
  light.light_specular=.24
  light.visible=false
  add_child(light);lights.append(light)

func _physics_process(dt:float)->void:
 if environment==null or not is_instance_valid(game.player):return
 timer-=dt
 var p:Vector3=game.player.global_position
 if timer<=0. and previous.distance_squared_to(p)>1.3:
  timer=.4;previous=p
  var base:=p+Vector3.UP*1.64
  var state:=get_world_3d().direct_space_state
  var cover:=0.
  for ray:Vector3 in [Vector3.UP,Vector3(-.40,1,.22),Vector3(.40,1,-.22)]:
   var q:=PhysicsRayQueryParameters3D.create(base,base+ray*25.,1,[game.player.get_rid()])
   var hit:=state.intersect_ray(q)
   if not hit.is_empty():cover+=1./3.
  target_eyes=cover
  if p.y< -2.:target_eyes=maxf(target_eyes,.85)
  select_portals(p)
 # Adapt gradually when leaving an enclosed shopping street for a sunlit terrace.
 eyes=lerpf(eyes,target_eyes,1.-exp(-dt*.95))
 environment.tonemap_exposure=lerpf(.88,1.035,eyes)
 environment.ambient_light_energy=lerpf(.56,.49,eyes)
 environment.ambient_light_sky_contribution=lerpf(.84,.56,eyes)
 environment.ambient_light_color=Color("#e4ecf5").lerp(Color("#eed8c4"),eyes)

func select_portals(p:Vector3)->void:
 var options:Array=[]
 for row:Dictionary in portals:
  var middle:=Vector2(row.center[0],row.center[1])
  var dist:=middle.distance_to(Vector2(p.x,p.z))
  if dist>float(row.reach)*1.85 or p.y< -1. or p.y>17.5:continue
  for h:float in [4.65,10.1,15.6]:
   var pos:=Vector3(middle.x,h,middle.y)
   options.append([pos.distance_squared_to(p),pos,row])
 options.sort_custom(func(a,b):return a[0]<b[0])
 for i in lights.size():
  var light:=lights[i]
  light.visible=i<options.size()
  if not light.visible:continue
  var row:Dictionary=options[i][2]
  light.position=options[i][1];light.omni_range=row.reach
  light.omni_attenuation=1.2
  light.light_color=Color("#e5edf7") if row.wing=="A" else Color("#ffe7cb")
  light.light_energy=.65 if light.position.y>12. else .39
