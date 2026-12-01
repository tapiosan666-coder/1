extends RefCounted
## Interior fittings travel with their working cabin; external indicators are driven by the original lift state.
const DIRECTORY := "res://assets/v39architecture/lifts/"
var game:Node3D
var models:Dictionary={}
var families:Dictionary={}
var cars:Dictionary={}
var landings:Dictionary={}
var finish:Material
var enabled:=false

func setup(scene:Node3D,material:Material)->void:
 game=scene
 finish=material
 families=game.read_json("res://source/v39architecture/lift-style-map.json")
 enabled=true

func get_model(type:String,style:String)->ArrayMesh:
 var id:=type+"_"+style
 if not models.has(id):
  models[id]=load(DIRECTORY+id+".res")
 return models[id]

func mesh_node(parent:Node3D,tag:String,mesh:ArrayMesh)->MeshInstance3D:
 var node:=MeshInstance3D.new()
 node.name=tag
 node.mesh=mesh
 node.material_override=finish
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 node.visibility_range_end=58.
 parent.add_child(node)
 return node

func label(parent:Node3D,name_:String,text_:String,at:Vector3,size_m:float)->Label3D:
 var result:=Label3D.new()
 result.name=name_
 result.position=at
 result.font=game.font
 result.font_size=56
 result.pixel_size=size_m/56.
 result.outline_size=0
 result.modulate=Color("#f5edd8")
 result.text=text_
 result.visibility_range_end=28.
 parent.add_child(result)
 return result

func outfit_cabin(r:Dictionary,style:String)->void:
 var cab:Node3D=r.car
 var display:Label3D=game.elevators.cabin_displays.get(r.data.id)
 if display!=null and display.global_basis.determinant()<0.:
  var readable:=display.global_basis
  readable.x=-readable.x
  display.global_basis=readable
 mesh_node(cab,"FittedCabin",get_model("cabin",style))
 for panel:MeshInstance3D in r.car_panels:
  panel.mesh=get_model("gate",style)
  panel.material_override=finish
 var lamp:=OmniLight3D.new()
 lamp.name="LiftCeilingGlow"
 lamp.position=Vector3(0,2.14,.08)
 lamp.light_color=Color("#fff0d6")
 lamp.light_energy=.84
 lamp.omni_range=3.0
 lamp.omni_attenuation=1.4
 lamp.shadow_enabled=false
 lamp.visible=false
 cab.add_child(lamp)
 cars[r.data.id]=lamp

func outfit_landing(r:Dictionary,stop:int,style:String)->Dictionary:
 var d:Dictionary=r.data
 var leaf:StaticBody3D=r.doors[stop]
 var surround:=Node3D.new()
 surround.name="MeasuredDoorSurround"
 # Original elevator nodes use a mirrored inside-facing basis. This frame has a positive determinant and reads from the lobby.
 leaf.add_child(surround)
 var outward:=Vector3(-float(d.inside[0]),0,-float(d.inside[1])).normalized()
 surround.global_basis=Basis(Vector3.UP.cross(outward),Vector3.UP,outward)
 mesh_node(surround,"LandingPortal",get_model("hall",style))
 for p:MeshInstance3D in leaf.get_meta("panels"):
  p.mesh=get_model("slide",style)
  p.material_override=finish
 # Exchange the original oversized stop sign for the same stop name on the framed header.
 var shaft:Node=game.elevators.get_node_or_null("EnclosedShaft_"+str(d.id))
 if shaft!=null:
  for child in shaft.get_children():
   if child is Label3D and absf(child.position.y-float(d.stops[stop].y)-2.48)<.025:
    child.hide()
 var floor_label:=str(d.stops[stop].label)
 label(surround,"Floor", "EV    "+floor_label, Vector3(0,2.474,.157),.21)
 var station_x:float=(float(d.width)+.14+float(d.door_width))*.25
 var arrival:=label(surround,"CarIndicator","",Vector3(station_x,1.525,.160),.077)
 return {"display":arrival,"root":surround,"last":""}

func status(r:Dictionary)->String:
 var d:Dictionary=r.data
 var nearest:int=int(r.current)
 if r.state=="moving":
  var height:float=r.car.position.y
  for k in d.stops.size():
   if absf(height-float(d.stops[k].y))<absf(height-float(d.stops[nearest].y)):
    nearest=k
 var direction:=""
 if r.state in ["closing","moving"]:
  direction="↑ " if float(d.stops[int(r.target)].y)>float(d.stops[int(r.current)].y) else "↓ "
 return direction+str(d.stops[nearest].label)

func update(p:Vector3,deadline:int=0)->void:
 if not enabled or not is_instance_valid(game.elevators):return
 for r:Dictionary in game.elevators.records:
  if deadline>0 and Time.get_ticks_usec()>=deadline:return
  var d:Dictionary=r.data
  var id:String=d.id
  if not families.has(id):continue
  var dx:=p.x-float(d.door_xz[0])
  var dz:=p.z-float(d.door_xz[2])
  var dxz:=dx*dx+dz*dz
  if cars.has(id):
   var lamp:OmniLight3D=cars[id]
   lamp.visible=dxz<31. and absf(p.y-r.car.position.y)<2.7
  if dxz>47.*47.:continue
  var style:String=families[id]
  if not cars.has(id):outfit_cabin(r,style)
  var value:=status(r)
  for k in d.stops.size():
   if deadline>0 and Time.get_ticks_usec()>=deadline:return
   var height:float=d.stops[k].y
   if absf(height-p.y)>7.5:continue
   var key:=id+"/"+str(k)
   if not landings.has(key):landings[key]=outfit_landing(r,k,style)
   var site:Dictionary=landings[key]
   if value!=site.last:
    site.display.text=value
    site.last=value
