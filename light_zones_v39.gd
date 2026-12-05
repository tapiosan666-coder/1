extends Node3D
## Diffuse light borrowed from the skylight openings, with measured indoor/outdoor eye adaptation.
var game
var day:Node
var environment:Environment
var eyes:=0.0
var target_eyes:=0.0
var last_adaptation:=Vector3.INF
var timer:=0.0
var bounce:=Color("#fff0d9")
var target_bounce:=Color("#fff0d9")
var previous:=Vector3.INF
var portals:Array=[]
var lights:Array[SpotLight3D]=[]

func setup(owner_game)->void:
 name="AtriumDaylight"
 game=owner_game
 day=game.get_node_or_null("MallDayV42")
 environment=get_world_3d().environment
 if environment==null:return
 portals=game.read_json("res://source/v39field/skylights.json")
 for i in 3:
  var light:=SpotLight3D.new()
  light.rotation.x=-PI*.5
  light.spot_angle_attenuation=.65
  light.shadow_enabled=false
  light.light_specular=.22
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
  # A roof over a seat does not give an open terrace the fill of an enclosed shop.
  # The room polygons also distinguish a roof café from the neighbouring deck.
  var sound:Node=game.get_node_or_null("MallSound")
  if cover>.25 and ((p.z< -183. and p.y> -1.) or p.y>15.9) and sound and sound.is_outdoor(p):
   var sides:=0
   for side:Vector3 in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
    var opening:=PhysicsRayQueryParameters3D.create(base,base+side*10.+Vector3.UP*1.7,1,[game.player.get_rid()])
    if state.intersect_ray(opening).is_empty():sides+=1
   cover*=1.-.19*sides
  target_eyes=cover
  if p.y< -2.:target_eyes=maxf(target_eyes,.85)
  # The three envelope centres are well apart. Blend the fill across the
  # connecting bridges rather than switching it at a wing boundary.
  var cedar:=1.-smoothstep(164.,247.,p.x)
  var open_court:=1.-smoothstep(-235.,-145.,p.z)
  target_bounce=Color("#f1ece1").lerp(Color("#ffe5c7"),cedar).lerp(Color("#e1edf2"),open_court)
  if p.y < -2.:
   target_bounce=target_bounce.lerp(Color("#ffebd4"),.52)
  select_portals(p)
 # Adapt gradually when leaving an enclosed shopping street for a sunlit terrace.
 eyes=lerpf(eyes,target_eyes,1.-exp(-dt*.95))
 bounce=bounce.lerp(target_bounce,1.-exp(-dt*1.5))
 var dusk:float=day.evening if day!=null else 0.0
 var night:float=day.night if day!=null else 0.0
 var adaptation:=Vector3(eyes,dusk,night)
 if last_adaptation.distance_squared_to(adaptation)<.000001 and bounce.is_equal_approx(target_bounce):return
 last_adaptation=adaptation
 environment.tonemap_exposure=lerpf(.88-.14*night,1.04-.065*night,eyes)
 # Under cover the bounce comes from the room. Outside the sky colours the
 # materials, while glazing and brushed metal keep their different roughness.
 environment.ambient_light_energy=lerpf(.50-.33*night,.46+.035*night,eyes)
 environment.ambient_light_sky_contribution=lerpf(.80,.26,eyes)
 environment.ambient_light_color=Color("#d5e5f8").lerp(Color("#c7c6cf"),dusk*.65).lerp(Color("#859dbf"),night).lerp(bounce,eyes)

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
  light.position=options[i][1]
  # Flood the coloured soffit and floor from the existing light well. The
  # wide cone is sized to the recorded opening; it does not light the roof above it.
  var aperture:float=row.radius
  light.spot_range=minf(float(row.reach),9.0+aperture*.38)
  light.spot_angle=rad_to_deg(atan2(aperture,5.35))
  light.spot_attenuation=.9
  light.light_color=Color("#e4eef8") if row.wing=="A" else Color("#ffe4bc")
  light.light_energy=.95 if light.position.y>12. else .69
