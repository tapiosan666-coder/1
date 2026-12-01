extends Node3D
## Stable IDs have independent origins and short, swept travel lanes. Only the nearby render buffers are submitted.
const TILE := 18.
const VISIBLE_RADIUS := 62.
const Rules=preload("res://gameplay_v39_rules.gd")
var mode
var rows:Array
var areas:Dictionary
var tags:Array[String]=[]
var homes:=PackedVector3Array()
var tracks:=PackedVector3Array()
var grid:Dictionary={}
var material:ShaderMaterial
var batches:Array[MultiMesh]=[]
var near_ids:Array[int]=[]
var render_elapsed:=0.
var last_center:=Vector3.INF
var candidate_clock:=0.
var attracted:Dictionary={}
var falls:Dictionary={}
var apertures:Dictionary={}
var disc:PlaneMesh
var clock:=0.
var finished:=false
var near_mesh:Mesh
var far_mesh:Mesh
func setup(controller,layout:Dictionary)->void:
 mode=controller;rows=layout.records;areas=layout.areas
 for i in rows.size():
  var s:Array=rows[i];var home:=Vector3(s[0],s[1],s[2]);homes.append(home)
  tracks.append(Vector3(s[3],0.,s[4]));var k:=tile(home)
  if not grid.has(k):grid[k]=[]
  grid[k].append(i)
 tags.resize(rows.size())
 for key:String in areas:
  var zone:Dictionary=areas[key]
  for i in range(zone.start,zone.start+zone.count):tags[i]=key
 var data:Dictionary=mode.game.read_json("res://assets/gameplay/gait.json")
 var img:=Image.create_from_data(data.width,data.height,false,Image.FORMAT_RGBAH,Marshalls.base64_to_raw(data.rgba_half))
 material=ShaderMaterial.new();material.shader=load("res://assets/gameplay/pedestrian.gdshader");material.set_shader_parameter("pose_palette",ImageTexture.create_from_image(img))
 disc=PlaneMesh.new();disc.size=Vector2(1.32,1.32)
 var clothes:=PackedColorArray()
 for hex in ["596d80","9b6858","668578","86758f","c28161","556463","ada093","756969","516785","ad9372","7d8772","a58b99"]:clothes.append(Color(hex).srgb_to_linear())
 material.set_shader_parameter("outfits",clothes)
 near_mesh=load("res://assets/gameplay/pedestrian.res");far_mesh=load("res://assets/gameplay/pedestrian-far.res")
 var library:Array[Mesh]=[near_mesh,far_mesh,preload("res://assets/gameplay/satchel.res"),preload("res://assets/gameplay/carrier.res")]
 for i in library.size():
  var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true;mm.mesh=library[i]
  mm.instance_count=48;mm.visible_instance_count=0
  var group:=MultiMeshInstance3D.new();group.multimesh=mm;group.material_override=material
  group.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if i==1 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
  add_child(group);batches.append(mm)
func tile(pos:Vector3)->Vector3i:
 return Vector3i(floori(pos.x/TILE),floori(pos.y/5.),floori(pos.z/TILE))
func seek_area(p:Vector3,r:float)->Array[int]:
 var ids:Array[int]=[]
 var extra:=r+8.;var lo:=tile(p-Vector3(extra,r+.3,extra));var hi:=tile(p+Vector3(extra,r+.3,extra))
 if r>130.:
  for id in rows.size():
   if homes[id].distance_squared_to(p)<extra*extra:ids.append(id)
  return ids
 for x in range(lo.x,hi.x+1):
  for z in range(lo.z,hi.z+1):
   for y in range(lo.y,hi.y+1):
    for id:int in grid.get(Vector3i(x,y,z),[]):ids.append(id)
 return ids
func walk_phase(id:int)->Vector2:
 var length:=tracks[id].length()
 if length<.01:return Vector2.ZERO
 var speed:=.86+float(id%9)*.035
 var travel:=length/speed
 var rest:=1.4+float(id%6)*.42
 var cycle:=2.*(travel+rest)
 var step:=fposmod(clock+float(id%103)*.431,cycle)
 if step<travel:return Vector2(step/travel,1.)
 if step<travel+rest:return Vector2(1.,0.)
 if step<2.*travel+rest:return Vector2(1.-(step-travel-rest)/travel,-1.)
 return Vector2.ZERO
func walk_heading(id:int)->float:
 var path:=tracks[id]
 var travel:=path.length()/(.86+float(id%9)*.035)
 var rest:=1.4+float(id%6)*.42
 var step:=fposmod(clock+float(id%103)*.431,2.*(travel+rest))
 var yaw:=atan2(-path.x,-path.z)
 if step<travel:return yaw
 if step<travel+rest:return yaw+PI*smoothstep(rest*.16,rest*.83,step-travel)
 if step<2.*travel+rest:return yaw+PI
 return yaw+PI*(1.-smoothstep(rest*.16,rest*.83,step-2.*travel-rest))
func position_of(id:int)->Vector3:
 if id<0 or id>=homes.size():return Vector3.INF
 var phase:=walk_phase(id)
 if attracted.has(id):
  var v:Array=attracted[id]
  var blend:=minf(clampf((clock-float(v[0]))/1.85,0.,1.),clampf((float(v[1])-clock)/1.85,0.,1.))
  phase.x=lerpf(phase.x,float(v[2]),blend)
 return homes[id]+tracks[id]*phase.x
func attract(center:Vector3,seconds:float)->void:
 for i in mode.nearby(center,18.):
  var path:=tracks[i];var length:=path.length_squared()
  if length<.05 or not mode.clear_sight(center+Vector3.UP,position_of(i)+Vector3.UP):continue
  attracted[i]=[clock,clock+seconds,clampf((center-homes[i]).dot(path)/length,0.,1.)]
func on_resolved(id:int)->void:
 falls[id]=0.
 if mode.game.player.position.distance_squared_to(position_of(id))>48.*48.:return
 var piece:=MeshInstance3D.new();piece.mesh=disc;piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var ink:=ShaderMaterial.new();ink.shader=preload("res://assets/gameplay/echo_aperture.gdshader")
 piece.material_override=ink;piece.position=position_of(id)+Vector3.UP*.012;add_child(piece);apertures[id]=piece
func reset()->void:
 for p in apertures.values():p.queue_free()
 apertures.clear();clock=0.;falls.clear();attracted.clear();last_center=Vector3.INF;near_ids.clear()
 for mm in batches:mm.visible_instance_count=0
func _process(dt:float)->void:
 if not mode or not mode.active:return
 var paused:bool=not mode.active_play()
 var frozen:bool=mode.game.get("field_kit")!=null and mode.game.field_kit.freeze_active()
 if not paused and not frozen:clock+=dt
 for id:int in attracted.keys():
  if clock>=attracted[id][1]:attracted.erase(id)
 if not paused:
  for id:int in falls.keys():
   falls[id]+=dt
   if apertures.has(id):
    var pulse:float=sin(clampf(falls[id]/.69,0.,1.)*PI)
    apertures[id].scale=Vector3.ONE*maxf(.01,sqrt(pulse))
    apertures[id].material_override.set_shader_parameter("collapse",1.-pulse)
   if falls[id]>.68:
    falls.erase(id)
    if apertures.has(id):apertures[id].queue_free();apertures.erase(id)
 if material:material.set_shader_parameter("motion_clock",clock)
 var p:Vector3=mode.game.player.position
 render_elapsed+=dt;candidate_clock+=dt
 if last_center.distance_squared_to(p)>4.0 or candidate_clock>.58:
  near_ids=seek_area(p,VISIBLE_RADIUS);last_center=p;candidate_clock=0.;render_elapsed=1.
 if render_elapsed<.065:return
 render_elapsed=0.;render_near(p)
func render_near(p:Vector3)->void:
 var buckets:Array=[[],[],[],[]];var bounds:Array=[AABB(),AABB(),AABB(),AABB()]
 for id in near_ids:
  if mode.run.eliminated[id] and not falls.has(id):continue
  var pos:=position_of(id);var d:=p.distance_squared_to(pos)
  if d>VISIBLE_RADIUS*VISIBLE_RADIUS or absf(p.y-pos.y)>11.5:continue
  var bi:=0 if d<15.*15. else 1
  if mode.game.player.camera and d>3 and not mode.game.player.camera.is_position_in_frustum(pos+Vector3.UP) and not mode.game.player.camera.is_position_in_frustum(pos+Vector3.UP*1.8):continue
  var role:int=rows[id][6];var yaw:float=rows[id][5]
  var phase:=walk_phase(id)
  if role==1:
   if phase.y==0.:role=0
   yaw=walk_heading(id)
  if falls.has(id):pos.y-=pow(falls[id]/.68,2.)*2.55
  var freq:=((.86+float(id%9)*.035)/1.18) if role==1 else .18
  var data:=Color(fposmod(float(id)*.371,1.),float(role),float(id%12),freq)
  var feet:=Transform3D(Basis(Vector3.UP,yaw).scaled_local(Vector3.ONE*(.955+.007*(id%13))),pos)
  var aabb:=AABB(pos-Vector3(.64,.2,.64),Vector3(1.28,2.35,1.28))
  bounds[bi]=aabb if buckets[bi].is_empty() else (bounds[bi] as AABB).merge(aabb)
  buckets[bi].append([feet,data])
  if d<31.*31. and id%6 in [1,3]:
   var bag:=2 if id%6==1 else 3
   bounds[bag]=aabb if buckets[bag].is_empty() else (bounds[bag] as AABB).merge(aabb)
   buckets[bag].append([feet,data])
 for i in batches.size():
  var mm:=batches[i];var values:Array=buckets[i]
  if values.size()>mm.instance_count:mm.instance_count=ceili(values.size()/32.)*32
  mm.visible_instance_count=values.size()
  if not values.is_empty():mm.custom_aabb=bounds[i]
  for j in values.size():
   mm.set_instance_transform(j,values[j][0]);mm.set_instance_custom_data(j,values[j][1])
