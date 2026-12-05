extends Node3D
## Stable IDs have independent origins and short, swept travel lanes. Only the nearby render buffers are submitted.
const NearCast=preload("res://assets/characters/near_cast.gd")
var close_cast:=NearCast.new()
var cast_time:=0.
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
var cast_target_material:ShaderMaterial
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
var distance_material:ShaderMaterial
var distant_material:ShaderMaterial
var base_pose:Array[Transform3D]=[]
var base_data:=PackedColorArray()
var lane_bounds:Array[AABB]=[]
var tile_bounds:Dictionary={}
var floor_min:=10000
var floor_max:=-10000
var previous:Array=[[],[],[],[],[]]
var submitted_override:Dictionary={}
var last_direction:=Vector3.ZERO
var last_fov:=-1.
var was_overridden:=false
var visible_ids:Dictionary={}
var visibility_dirty:=true
var shader_clock:=INF
var lane_times:=PackedFloat64Array()
var stationary:=PackedByteArray()

func _prepare_lane(id:int,row:Array,home:Vector3,path:Vector3,key:Vector3i)->void:
 var length_m:=path.length()
 var yaw:float=atan2(-path.x,-path.z) if length_m>.01 else float(row[5])
 var size:=.955+.007*(id%13)
 base_pose.append(Transform3D(Basis(Vector3.UP,yaw).scaled_local(Vector3.ONE*size),home))
 base_data.append(Color(float(id%1024),float((id >> 10)*4+int(row[6])),length_m,0.))
 stationary.append(int(length_m<.01))
 lane_times.append(length_m/(.86+float(id%9)*.035))
 var feet:=AABB(home-Vector3(.68,.2,.68),Vector3(1.36,2.44,1.36))
 feet=feet.merge(AABB(feet.position+path,feet.size))
 lane_bounds.append(feet)
 tile_bounds[key]=feet if not tile_bounds.has(key) else (tile_bounds[key] as AABB).merge(feet)
 floor_min=mini(floor_min,key.y);floor_max=maxi(floor_max,key.y)

func setup(controller,layout:Dictionary)->void:
 add_child(close_cast)
 mode=controller;rows=layout.records;areas=layout.areas
 for i in rows.size():
  var s:Array=rows[i];var home:=Vector3(s[0],s[1],s[2]);homes.append(home)
  tracks.append(Vector3(s[3],0.,s[4]));var k:=tile(home)
  if not grid.has(k):grid[k]=[]
  grid[k].append(i)
  _prepare_lane(i,s,home,tracks[i],k)
 tags.resize(rows.size())
 for key:String in areas:
  var zone:Dictionary=areas[key]
  for i in range(zone.start,zone.start+zone.count):tags[i]=key
 var data:Dictionary=mode.game.read_json("res://assets/v41/motion/gait.json")
 var img:=Image.create_from_data(data.width,data.height,false,Image.FORMAT_RGBAH,Marshalls.base64_to_raw(data.rgba_half))
 material=ShaderMaterial.new();material.shader=load("res://assets/gameplay/pedestrian.gdshader");material.set_shader_parameter("pose_palette",ImageTexture.create_from_image(img))
 disc=PlaneMesh.new();disc.size=Vector2(1.32,1.32)
 var clothes:=PackedColorArray()
 for hex in ["71869c","ae7059","66968b","8d799b","bf855c","5c7475","b4aaa1","8e6c70","526b92","b79c68","7f907b","aa8a9d"]:clothes.append(Color(hex).srgb_to_linear())
 material.set_shader_parameter("outfits",clothes)
 distance_material=ShaderMaterial.new()
 distance_material.shader=load("res://assets/gameplay/v40/distance.gdshader")
 distance_material.set_shader_parameter("baked_vertices",ImageTexture.create_from_image(load("res://assets/v41/motion/poses.res")))
 distance_material.set_shader_parameter("outfits",clothes)
 for m:ShaderMaterial in [material,distance_material]:
  m.set_shader_parameter("walk_cycle_metres",preload("res://shopper_gait_v40.gd").CYCLE_METRES)
 distant_material=distance_material.duplicate()
 distant_material.set_shader_parameter("distant_pose_steps",true)
 var library:Array[Mesh]=[null,null,preload("res://assets/gameplay/satchel.res"),preload("res://assets/gameplay/carrier.res"),null]
 if NearCast.Cast.use_original():
  near_mesh=load("res://assets/v41/motion/commuter.res");far_mesh=load("res://assets/v41/motion/mid.res")
  library[0]=near_mesh;library[1]=far_mesh;library[4]=load("res://assets/v41/motion/far.res")
 if not NearCast.Cast.use_original():
  near_mesh=load("res://assets/characters/linen-mid.res")
  far_mesh=load("res://assets/characters/linen-far.res")
  library[0]=near_mesh;library[1]=far_mesh;library[4]=far_mesh
  cast_target_material=ShaderMaterial.new()
  cast_target_material.shader=preload("res://assets/characters/targets.gdshader")
  cast_target_material.set_shader_parameter("pose_palette",near_mesh.surface_get_material(0).get_shader_parameter("pose_palette"))
  cast_target_material.set_shader_parameter("walk_cycle_metres",NearCast.Cast.STRIDE.linen)
  var tones:=PackedColorArray()
  for hex:String in ["ffffff","e6cab8","a5c7c2","b8b4dc","e5c599","a0bac8","e2dbbd","d5a9b2","9fb6d5","d7c29b","bed3ae","ccb3d5"]:tones.append(Color(hex).srgb_to_linear())
  cast_target_material.set_shader_parameter("outfits",tones)
 for i in library.size():
  var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true;mm.mesh=library[i]
  mm.instance_count=48;mm.visible_instance_count=0
  var group:=MultiMeshInstance3D.new();group.multimesh=mm;group.material_override=distant_material if i==4 else (distance_material if i==1 else material)
  if cast_target_material and i in [0,1,4]:group.material_override=cast_target_material
  group.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if i==1 or i==4 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
  group.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
  add_child(group)
  # Slots change owners as the camera turns. Their lane animation is interpolated in the shader.
  RenderingServer.multimesh_set_physics_interpolated(mm.get_rid(),false)
  batches.append(mm)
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
   for y in range(maxi(lo.y,floor_min),mini(hi.y,floor_max)+1):
    var cell:=Vector3i(x,y,z)
    if grid.has(cell):ids.append_array(grid[cell])
 return ids
func walk_phase(id:int)->Vector2:
 return lane_at(id,clock)
func lane_at(id:int,time:float)->Vector2:
 if stationary[id]:return Vector2.ZERO
 var travel:=lane_times[id]
 var rest:=1.4+float(id%6)*.42
 var cycle:=2.*(travel+rest)
 var step:=fposmod(time+float(id%103)*.431,cycle)
 if step<travel:return Vector2(step/travel,1.)
 if step<travel+rest:return Vector2(1.,0.)
 if step<2.*travel+rest:return Vector2(1.-(step-travel-rest)/travel,-1.)
 return Vector2.ZERO
func walk_heading(id:int)->float:
 var path:=tracks[id]
 var travel:=lane_times[id]
 var rest:=1.4+float(id%6)*.42
 var step:=fposmod(clock+float(id%103)*.431,2.*(travel+rest))
 var yaw:=atan2(-path.x,-path.z)
 if step<travel:return yaw
 if step<travel+rest:return yaw+PI*smoothstep(rest*.16,rest*.83,step-travel)
 if step<2.*travel+rest:return yaw+PI
 return yaw+PI*(1.-smoothstep(rest*.16,rest*.83,step-2.*travel-rest))
func position_of(id:int)->Vector3:
 if id<0 or id>=homes.size():return Vector3.INF
 if stationary[id]:return homes[id]
 return homes[id]+tracks[id]*fraction_at(id,clock)
func fraction_at(id:int,time:float)->float:
 var fraction:=lane_at(id,time).x
 if attracted.has(id):
  var v:Array=attracted[id]
  var blend:=minf(clampf((time-float(v[0]))/1.85,0.,1.),clampf((float(v[1])-time)/1.85,0.,1.))
  fraction=lerpf(fraction,float(v[2]),blend)
 return fraction
func attract(center:Vector3,seconds:float)->void:
 for i in mode.nearby(center,18.):
  var path:=tracks[i];var length:=path.length_squared()
  if length<.05 or not mode.clear_sight(center+Vector3.UP,position_of(i)+Vector3.UP):continue
  visibility_dirty=true
  attracted[i]=[clock,clock+seconds,clampf((center-homes[i]).dot(path)/length,0.,1.),walk_heading(i),clock]
func on_resolved(id:int)->void:
 visibility_dirty=true
 falls[id]=0.
 if mode.game.player.position.distance_squared_to(position_of(id))>48.*48.:return
 var piece:=MeshInstance3D.new();piece.mesh=disc;piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var ink:=ShaderMaterial.new();ink.shader=preload("res://assets/gameplay/echo_aperture.gdshader")
 piece.material_override=ink;piece.position=position_of(id)+Vector3.UP*.012;add_child(piece);apertures[id]=piece
func reset()->void:
 for p in apertures.values():p.queue_free()
 close_cast.clear_cast()
 apertures.clear();clock=0.;falls.clear();attracted.clear();last_center=Vector3.INF;near_ids.clear()
 previous=[[],[],[],[],[]];submitted_override.clear();visible_ids.clear();last_direction=Vector3.ZERO;visibility_dirty=true
 for mm in batches:mm.visible_instance_count=0
func _process(dt:float)->void:
 if not mode or not mode.active:return
 var paused:bool=not mode.active_play()
 var frozen:bool=mode.game.get("field_kit")!=null and mode.game.field_kit.freeze_active()
 if not paused and not frozen:clock+=dt
 for id:int in attracted.keys():
  if clock>=attracted[id][1]:
   attracted.erase(id);visibility_dirty=true
 if not paused:
  for id:int in falls.keys():
   falls[id]+=dt
   if apertures.has(id):
    var pulse:float=sin(clampf(falls[id]/.69,0.,1.)*PI)
    apertures[id].scale=Vector3.ONE*maxf(.01,sqrt(pulse))
    apertures[id].material_override.set_shader_parameter("collapse",1.-pulse)
   if falls[id]>.68:
    falls.erase(id);visibility_dirty=true
    if apertures.has(id):apertures[id].queue_free();apertures.erase(id)
 if clock!=shader_clock:
  shader_clock=clock
  if cast_target_material:cast_target_material.set_shader_parameter("motion_clock",clock)
  material.set_shader_parameter("motion_clock",clock)
  distance_material.set_shader_parameter("motion_clock",clock)
  distant_material.set_shader_parameter("motion_clock",clock)
 var p:Vector3=mode.game.player.position
 var camera:Camera3D=mode.game.player.camera
 var direction:Vector3=-camera.global_basis.z if camera else Vector3.FORWARD
 var overrides:=not attracted.is_empty() or not falls.is_empty()
 render_elapsed+=dt;candidate_clock+=dt
 var moved:=last_center.distance_squared_to(p)>.09
 var rotated:=last_direction.dot(direction)<.9998
 var lens:=camera.fov if camera else 0.
 if moved or rotated or last_fov!=lens or candidate_clock>.22 or visibility_dirty or was_overridden!=overrides:
  refresh_visibility(p,camera)
  last_center=p;last_direction=direction;last_fov=lens;candidate_clock=0.;render_elapsed=0.
  render_near(p);visibility_dirty=false
 elif not visible_ids.is_empty() and render_elapsed>=.025:
  render_elapsed=0.;update_overrides()
 var elapsed:=maxf(0.,clock-cast_time)
 for id:int in close_cast.live:
  var actor=close_cast.live[id]
  var feet:=position_of(id)
  var heading:=float(rows[id][5]) if stationary[id] else walk_heading(id)
  if attracted.has(id):
   var delta:=fraction_at(id,clock)-fraction_at(id,clock-.04)
   heading=float(attracted[id][3]) if absf(delta)<.0001 else atan2(-tracks[id].x,-tracks[id].z)+(PI if delta<0. else 0.)
  actor.match_identity(mode.appearance,id)
  actor.perform_at(feet,heading,"Walk" if not stationary[id] else "Idle",clock,elapsed)
 cast_time=clock
 was_overridden=overrides

func refresh_visibility(p:Vector3,camera:Camera3D)->void:
 near_ids.clear()
 var planes:Array[Plane]=camera.get_frustum() if camera else []
 var extra:=VISIBLE_RADIUS+8.
 var lo:=tile(p-Vector3(extra,11.6,extra));var hi:=tile(p+Vector3(extra,11.6,extra))
 for x in range(lo.x,hi.x+1):
  for z in range(lo.z,hi.z+1):
   for y in range(maxi(floor_min,lo.y),mini(floor_max,hi.y)+1):
    var key:=Vector3i(x,y,z)
    if not tile_bounds.has(key):continue
    var box:AABB=tile_bounds[key]
    var center:=box.get_center();var half:=box.size*.5
    var visible:=true
    for plane in planes:
     if plane.distance_to(center)>plane.normal.abs().dot(half)+5.:
      visible=false;break
    if visible:near_ids.append_array(grid[key])

func render_near(p:Vector3)->void:
 close_cast.begin()
 var buckets:Array=[[],[],[],[],[]]
 var camera:Camera3D=mode.game.player.camera
 var planes:Array[Plane]=camera.get_frustum() if camera else []
 for id in near_ids:
  if mode.run.eliminated[id] and not falls.has(id):continue
  var pos:=position_of(id);var d:=p.distance_squared_to(pos)
  if d>VISIBLE_RADIUS*VISIBLE_RADIUS or absf(p.y-pos.y)>11.5:continue
  var edge_margin:=.9+sqrt(d)*.020
  var outside:=false
  for plane in planes:
   if plane.distance_to(pos+Vector3.UP)>edge_margin:
    outside=true;break
  if outside:continue
  if not falls.has(id) and absf(p.y-pos.y)<2.4:
   var actor=close_cast.borrow(id,"linen",d)
   if actor!=null:
    actor.scale=Vector3.ONE*(.955+.007*(id%13))
    continue
  var group:=0 if d<225. else (1 if d<1444. else 4)
  buckets[group].append(id)
  if d<961.:
   if id%6==1:buckets[2].append(id)
   elif id%6==3:buckets[3].append(id)
 close_cast.finish()
 visible_ids.clear()
 for group in buckets.size():
  var ids:Array=buckets[group]
  var old:Array=previous[group]
  var changed:bool=ids!=old
  var mm:=batches[group]
  var resize:=ids.size()>mm.instance_count
  if resize:mm.instance_count=ceili(ids.size()/32.)*32
  var box:=AABB()
  for slot in ids.size():
   var id:int=ids[slot]
   if changed:
    var bounds:AABB=lane_bounds[id]
    box=bounds if slot==0 else box.merge(bounds)
   var manual:=attracted.has(id) or falls.has(id)
   if manual:
    if not visible_ids.has(id):visible_ids[id]=[]
    visible_ids[id].append(Vector2i(group,slot))
   elif resize or slot>=old.size() or old[slot]!=id or submitted_override.has(id):
    mm.set_instance_transform(slot,base_pose[id]);mm.set_instance_custom_data(slot,base_data[id])
  if changed:
   if not ids.is_empty():
    # The same visible shopper may collapse below the floor between membership refreshes.
    box.position.y-=2.6;box.size.y+=2.6;mm.custom_aabb=box
   mm.visible_instance_count=ids.size()
   previous[group]=ids
 update_overrides()

func update_overrides()->void:
 submitted_override.clear()
 for id:int in visible_ids:
  var feet:=base_pose[id]
  var data:=base_data[id]
  if attracted.has(id):
   var attraction:Array=attracted[id]
   var fraction:=fraction_at(id,clock)
   var distance:float=tracks[id].length()
   # Derive the gait from the attracted target's actual displacement, including its stationary hold.
   var speed:float=(fraction-fraction_at(id,clock-.04))*distance/.04
   var moving:=absf(speed)>.035
   var yaw:float=attraction[3]
   if moving:
    var along:Vector3=tracks[id] if speed>0. else -tracks[id]
    yaw=rotate_toward(yaw,atan2(-along.x,-along.z),2.7*maxf(0.,clock-float(attraction[4])))
   attraction[3]=yaw;attraction[4]=clock
   var scale_m:=.955+.007*(id%13)
   feet=Transform3D(Basis(Vector3.UP,yaw).scaled_local(Vector3.ONE*scale_m),homes[id]+tracks[id]*fraction)
   var phase:=clock*.18
   if moving:
    phase=distance*(fraction if speed>0. else 2.-fraction)/(preload("res://shopper_gait_v40.gd").CYCLE_METRES*scale_m)
   data.g=float((id>>10)*4+int(moving))
   data.b=fposmod(phase+float(id)*.371,1.)
   data.a=1.
  if falls.has(id):feet.origin.y-=pow(falls[id]/.68,2.)*2.55
  for dst:Vector2i in visible_ids[id]:
   batches[dst.x].set_instance_transform(dst.y,feet)
   batches[dst.x].set_instance_custom_data(dst.y,data)
  submitted_override[id]=true
