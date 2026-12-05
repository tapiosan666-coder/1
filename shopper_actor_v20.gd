extends "res://shopper_actor_v18.gd"
var acting=preload("res://shopper_acting_v41.gd").new()
const Gait = preload("res://shopper_gait_v40.gd")
const Wardrobe = preload("res://shopper_wardrobe_v39.gd")
static var costume_materials:Dictionary={}
const DistantVisual = preload("res://shopper_lod_v40.gd")
var proxy:MeshInstance3D
var proxy_pivot:Node3D
static func tinted(source:Material,color:Color) -> Material:
 var key:=str(source.resource_path)+"|"+source.resource_name+"|"+color.to_html()
 var cached:Material=costume_materials[key].get_ref() if costume_materials.has(key) else null
 if cached==null:
  cached=source.duplicate()
  cached.albedo_color=color
  costume_materials[key]=weakref(cached)
 return cached

const Cast = preload("res://assets/characters/performer.gd")
var cast_visual:Cast
var female:Node3D
var studio_visual:Node3D
var studio_cut:String=""
var gestures:SkeletonModifier3D
var street_eyes:Array[MeshInstance3D]=[]
var studio_face:MeshInstance3D
var activity:String="waiting"
var activity_time:float=0.
var speed_current:float=0.
var pass_check_at:=0.
var pass_request:=0.
var pass_amount:=0.
var gait_phase:float=0.
var last_travel_direction:=Vector3.ZERO
var motion_weight:float=0.
var seated_weight:float=0.
var pose_interval:float=0.
var pending_pose_dt:float=0.
var pending_pose_distance:float=0.
var pivot_phase:=0.
var pivot_weight:=0.
var foot_phase:Array=[0.,.5]
var visited_states:Dictionary={}
var maximum_y:float=-1000.
var mode_force:String=""
var seat_phase:float=6.6
var browse_phase:float=3.0
func setup(g,d:Dictionary)->void:
 setup_streamed(g,d,false)
func setup_streamed(g,d:Dictionary, use_proxy:bool)->void:
 var index:int=int(d.get("style",0))
 add_to_group("mall_shopper")
 studio_cut=Wardrobe.studio_cut(str(d.id))
 game=g;record=d.duplicate(true);record.stride_m=Gait.CYCLE_METRES;name=str(d.id);collision_layer=4;collision_mask=5;floor_snap_length=.30;floor_constant_speed=true;safe_margin=.015
 if use_proxy:
  proxy_pivot=Node3D.new();add_child(proxy_pivot);visual=proxy_pivot
  proxy=DistantVisual.new();proxy_pivot.add_child(proxy);proxy.setup(str(d.id))
  proxy_pivot.scale=Vector3.ONE*DistantVisual.detail_scale(str(d.id))
 else:install_detail()
 shape_node=CollisionShape3D.new();var capsule=CapsuleShape3D.new();capsule.radius=.34 if index%2==1 else .29;capsule.height=1.5 if d.role=="seated"else 1.8;shape_node.shape=capsule;shape_node.position.y=capsule.height/2;add_child(shape_node)
 position=Vector3(d.p[0],d.p[1]+.025,d.p[2]);rotation.y=float(d.get("yaw",0));last_position=position;minimum_y=position.y
 # Only the designated seat is an allowed self-contact; other architecture stays collidable.
 if d.get("seat_body")!=null:
  var seat:PhysicsBody3D
  if game!=null and game.shoppers_v18!=null and game.shoppers_v18.has_method("seat_for"):seat=game.shoppers_v18.seat_for(str(d.seat_body))
  elif game!=null:seat=game.find_child(str(d.seat_body).validate_node_name(),true,false) as PhysicsBody3D
  if seat is PhysicsBody3D:add_collision_exception_with(seat)

 if bool(record.get("seat_cycle",false)):position=vec(record.stand_point)+Vector3.UP*.025
 seat_phase=6.6+float(record.get("activity_offset",0));maximum_y=position.y;last_position=position;update_activity();pose(0.,false)
var mounting:Node3D
var mounting_parts:Array=[]
var mounting_eyes:Array[MeshInstance3D]=[]
var mounting_stage:=0

func install_detail()->void:
 # Authoring, close comparison and direct construction use the same path as the streamed actor.
 while not advance_detail(9223372036854775807):pass

func advance_detail(deadline:int)->bool:
 if rig!=null:return true
 if Time.get_ticks_usec()>=deadline:return false
 if not Cast.use_original():
  if mounting_stage==0:
   var cut:=Cast.wardrobe(str(record.id),bool(record.get("female_reference",false)))
   var performer:=Cast.new()
   performer.fit(load(Cast.scene_path(cut)),cut,str(record.id).hash())
   if not record.get("female_reference",false) and int(record.style)%2==1:performer.carry("satchel")
   performer.seat_height=float(record.get("seat_height",.47))
   performer.seat_back=.42 if record.get("seat_cycle",false) else 0.
   mounting=performer
   mounting_stage=1
   return false
  cast_visual=mounting
  visual=cast_visual
  add_child(visual)
  rig=cast_visual.rig
  record.stride_m=cast_visual.cycle_metres
  if proxy_pivot:proxy_pivot.hide()
  mounting=null;mounting_stage=0
  pose(clock,speed_current>.08)
  return true
 if mounting_stage==0:
  if record.get("female_reference",false):
   mounting=load("res://female_visual_v20.gd").new()
  elif not studio_cut.is_empty():
   mounting=load("res://female_visual_v19.gd").new("res://assets/v39/people/shopper-"+studio_cut+".glb")
   mounting.scale=Vector3.ONE*lerpf(.967,1.045,clampf((float(record.get("scale",.94))-.91)/.09,0.,1.))
  else:
   var scene:=load("res://assets/v19/character/shopper-motion.scn") as PackedScene
   mounting=scene.instantiate()
   mounting.scale=Vector3.ONE*float(record.get("scale",.95))
   collect(mounting,mounting_parts)
  mounting_stage=1
  return false
 if mounting_stage==1:
  if not studio_cut.is_empty() or record.get("female_reference",false):
   if not record.get("female_reference",false):studio_face=preload("res://shopper_face_v39.gd").apply(mounting.model,studio_cut)
   gestures=preload("res://shopper_gestures_v39.gd").new()
   mounting.rig.add_child(gestures)
   gestures.acting=acting
   gestures.phase=float(record.get("phase",0.))
  elif not record.get("female_reference",false):
   while not mounting_parts.is_empty() and Time.get_ticks_usec()<deadline:
    finish_piece(mounting_parts.pop_back())
   if not mounting_parts.is_empty():return false
   if int(record.style)%2==1:
    var scene:=load("res://assets/v18/models/crossbody_bag.glb") as PackedScene
    var carried:=BoneAttachment3D.new()
    carried.bone_name="Pelvis"
    mounting.get_node("Skeleton3D").add_child(carried)
    carried.add_child(scene.instantiate())
  mounting_stage=2
  return false
 # Original character is attached only after its geometry/materials are configured off-tree.
 visual=mounting
 add_child(visual)
 mounting=null;mounting_stage=0
 if record.get("female_reference",false):
  female=visual;rig=female.rig
 elif not studio_cut.is_empty():
  studio_visual=visual;rig=studio_visual.rig
 else:
  rig=visual.get_node("Skeleton3D")
  street_eyes.assign(mounting_eyes);mounting_eyes.clear()
 if proxy_pivot:
  proxy_pivot.hide()
  pose(clock,speed_current>.08)
 return true

func finish_piece(part:MeshInstance3D)->void:
 var label:=str(part.name)
 if label=="ContinuousClothing":
  part.mesh=Wardrobe.street_clothes(str(record.id))
  part.custom_aabb=AABB(Vector3(-.7,-.25,-.95),Vector3(1.4,2.5,1.9));part.visibility_range_end=75
 elif "hair" in label:
  part.mesh=Wardrobe.street_groom(str(record.id));part.scale=Vector3.ONE;part.visibility_range_end=55
 else:
  if label=="head":part.mesh=load("res://assets/v41/motion/street/face.res")
  if label in ["eye_l","eye_r"]:
   part.mesh=load("res://assets/v41/motion/street/"+label+".res")
   part.position=Vector3(-.041 if label=="eye_l" else .041,.191,-.092)
   mounting_eyes.append(part)
  if "head" in label or "hand" in label:
   for surface in part.mesh.get_surface_count():
    var skin:=part.mesh.surface_get_material(surface) as StandardMaterial3D
    if skin!=null and "skin" in skin.resource_name.to_lower():
     part.set_surface_override_material(surface,tinted(skin,[Color("d3a586"),Color("b8876d"),Color("dcb3a0")][int(record.style)%3]))
  part.visibility_range_end=22 if "eye" in label or "hand" in label else 65

func abandon_mount()->void:
 if mounting==null:return
 mounting.free();mounting=null;mounting_stage=0;mounting_parts.clear();mounting_eyes.clear()
 gestures=null;studio_face=null

func _exit_tree()->void:abandon_mount()

func discard_detail()->void:
 abandon_mount()
 if proxy_pivot==null or rig==null:return
 var previous:=visual
 rig=null;cast_visual=null;female=null;studio_visual=null;gestures=null;studio_face=null;street_eyes.clear()
 visual=proxy_pivot;proxy_pivot.show();previous.hide()
 if game!=null and game.shoppers_v18!=null and game.shoppers_v18.has_method("performance_snapshot"):
  game.shoppers_v18.retired_actors.append(previous)
 else:previous.queue_free()
 pose(clock,speed_current>.08)
static func source_paths(record:Dictionary)->PackedStringArray:
 var id:=str(record.id)
 if not Cast.use_original():return PackedStringArray([Cast.scene_path(Cast.wardrobe(id,bool(record.get("female_reference",false))))])
 if bool(record.get("female_reference",false)):return PackedStringArray(["res://assets/v41/people/shoppers/Atelier.glb","res://assets/v40/people/reference-walk.res","res://assets/v40/people/reference-pivot.res","res://assets/v41/people/shoppers/atelier-character.res"])
 var cut:=Wardrobe.studio_cut(id)
 if not cut.is_empty():return PackedStringArray(["res://assets/v39/people/shopper-"+cut+".glb","res://assets/v40/people/studio-walk.res","res://assets/v40/people/studio-pivot.res","res://assets/v40/people/finish-"+cut+".res"])
 var paths:=PackedStringArray(["res://assets/v19/character/shopper-motion.scn","res://assets/v41/motion/street/face.res","res://assets/v41/motion/street/eye_l.res","res://assets/v41/motion/street/eye_r.res",Wardrobe.street_clothes_path(id),Wardrobe.street_groom_path(id)])
 if int(record.style)%2==1:paths.append("res://assets/v18/models/crossbody_bag.glb")
 return paths
func resource_paths()->PackedStringArray:return source_paths(record)
func vec(a:Array)->Vector3:return Vector3(a[0],a[1],a[2])
func update_activity()->Dictionary:
 var target:Variant=null;var facing:float=float(record.get("yaw",0));var clip:String="Idle";var phase:float=0.
 if mode_force!="":activity=mode_force;activity_time=clock;return{"target":null,"yaw":facing,"clip":mode_force,"phase":clock}
 if bool(record.get("seat_cycle",false)):
  var t:float=seat_phase;var stand:Vector3=vec(record.stand_point);var home:Vector3=vec(record.home_point)
  if t<4.:activity="approach_seat";target=stand;clip="Walk";phase=t
  elif t<5.2:activity="turn_to_sit";phase=t-4.
  elif t<6.55:activity="sit_down";clip="SitDown";phase=t-5.2
  elif t<18.55:activity="seated";clip="SitIdle";phase=t-6.55
  elif t<19.9:activity="stand_up";clip="StandUp";phase=t-18.55
  elif t<23.:activity="leave_seat";target=home;clip="Walk";phase=t-19.9
  else:activity="waiting";phase=t-23.
  if activity=="approach_seat":facing=atan2(-(stand.x-position.x),-(stand.z-position.z))
  if female==null and studio_visual==null and not record.get("female_reference",false) and studio_cut.is_empty():
   set_capsule_pose(1.5 if activity in ["seated","sit_down","stand_up"] else 1.8,0.)
 elif record.role=="seated":activity="seated_static";clip="SitIdle";phase=clock
 elif record.role=="browsing"and bool(record.get("browse_cycle",false)):
  var t:float=browse_phase
  if t<3.:activity="approach_display";target=vec(record.browse_point);clip="Walk";phase=t
  elif t<10.:activity="browse";clip="Browse";phase=t-3.
  elif t<13.:activity="leave_display";target=vec(record.home_point);clip="Walk";phase=t-10.
  else:activity="waiting";phase=t-13.
 elif record.role=="walking":activity="walking";clip="Walk";phase=clock
 else:
  activity="browse"if record.role=="browsing"else str(record.role);clip="Browse"if activity=="browse"else"Idle";phase=clock
  if activity=="event"and game!=null and not game.commons_v16.fair_enabled:activity="waiting"
 if not visited_states.has(activity):visited_states[activity]=clock
 activity_time=phase;shown_role=activity;return{"target":target,"yaw":facing,"clip":clip,"phase":phase}
func _physics_process(dt:float)->void:
 if not enabled or frozen or(game!=null and game.ui!=null and game.ui.overlay!=""):return
 clock+=dt
 if bool(record.get("seat_cycle",false)):
  var stand:Vector3=vec(record.stand_point);var home:Vector3=vec(record.home_point)
  if seat_phase<4.:
   if Vector2(position.x-stand.x,position.z-stand.z).length()<.08:seat_phase=4.
  elif seat_phase<5.2:
   if absf(wrapf(rotation.y-float(record.yaw),-PI,PI))<.08:seat_phase=5.2
  elif seat_phase<19.9:seat_phase+=dt
  elif seat_phase<23.:
   if Vector2(position.x-home.x,position.z-home.z).length()<.08:seat_phase=23.
  else:
   seat_phase+=dt
   if seat_phase>=30.:seat_phase=0.
 if bool(record.get("browse_cycle",false)):
  if browse_phase<3.:
   if position.distance_to(vec(record.browse_point))<.10:browse_phase=3.
  elif browse_phase<10.:browse_phase+=dt
  elif browse_phase<13.:
   if position.distance_to(vec(record.home_point))<.10:browse_phase=13.
  else:
   browse_phase+=dt
   if browse_phase>=18.:browse_phase=0.
 acting.next_heading=0.
 var previous_yaw:=rotation.y
 var behaviour=update_activity();var target:Variant=behaviour.target;var path:Array=record.get("path",[]);var desired_speed:float=0.;var direction=Vector3.ZERO
 if record.role=="walking"and path.size()>1:
  if wait_time>0:wait_time-=dt
  else:target=vec(path[point_index])
 if target!=null:
  var delta:Vector3=target-position;delta.y=0
  if delta.length()<(.18 if record.role=="walking"else .065):
   if record.role=="walking":point_index=(point_index+1)%path.size();wait_time=.55+float(int(record.style)%3)*.25
  else:
   direction=steer_past(delta.normalized(),dt) if not Cast.use_original() and not record.get("uses_stairs",false) else delta.normalized();desired_speed=minf(float(record.speed),sqrt(2.*.9*maxf(0.,delta.length()-.025)))
   var heading:float=atan2(-direction.x,-direction.z)
   rotation.y=rotate_toward(rotation.y,heading,dt*1.9)
   var error:=wrapf(heading-rotation.y,-PI,PI)
   acting.next_heading=error
   desired_speed*=smoothstep(.03,.93,cos(error))
   # Pivot on the spot at a reversal; translate along the actual new facing at a corner.
   var travel_angle:=rotation.y+clampf(error,-.17,.17)
   direction=Vector3(-sin(travel_angle),0.,-cos(travel_angle))
   desired_speed *= nearby_people_speed_factor(direction)
 elif record.role != "walking":
  rotation.y = rotate_toward(rotation.y, float(behaviour.yaw), dt * 1.8)
 # Complete the braking stride before planting both feet at a stop.
 if direction.length_squared()>.01:
  last_travel_direction=direction
 speed_current=move_toward(speed_current,desired_speed,dt*(1.3 if desired_speed>speed_current else 2.0))
 var travel_m:=speed_current*dt
 if target!=null:
  var to_target:Vector3=target-position
  to_target.y=0.
  travel_m=minf(travel_m,to_target.length())
 velocity.x=last_travel_direction.x*travel_m/dt
 velocity.z=last_travel_direction.z*travel_m/dt
 velocity.y=0. if is_on_floor() else maxf(velocity.y-dt*20.,-20.)
 var previous_angle:=floor_max_angle
 if record.get("uses_stairs",false) and is_on_floor() and travel_m>.00001:
  var flat:=Vector3(velocity.x,0.,velocity.z)*dt
  if test_move(global_transform,flat):
   var probe:=global_position+flat.normalized()*.32+flat
   var query:=PhysicsRayQueryParameters3D.create(probe+Vector3.UP*.26,probe+Vector3.UP*.003,1,[get_rid()])
   var hit:=get_world_3d().direct_space_state.intersect_ray(query)
   if not hit.is_empty() and Vector3(hit.normal).y>.84:
    var rise:=float(hit.position.y)-global_position.y
    var lift:=Vector3.UP*(rise+safe_margin)
    if rise>.002 and not test_move(global_transform,lift) and not test_move(global_transform.translated(lift),flat):
     floor_max_angle=deg_to_rad(75.)
 move_and_slide()
 floor_max_angle=previous_angle
 var delta_actual:=position-last_position
 var moved:=Vector2(delta_actual.x,delta_actual.z).length()
 distance_walked+=moved
 minimum_y=minf(minimum_y,position.y)
 maximum_y=maxf(maximum_y,position.y)
 var cycle_m:=cast_visual.cycle_metres if cast_visual!=null else Gait.CYCLE_METRES
 if female!=null and female.reference_variant=="v19":cycle_m=.62
 gait_phase=fposmod(gait_phase+moved/(cycle_m*visual.scale.y),1.)
 motion_weight=move_toward(motion_weight,smoothstep(.018,.36,moved/dt),dt*5.)
 motion_samples+=1
 var turned:=absf(angle_difference(previous_yaw,rotation.y))
 var pivoting:=turned>dt*.18 and moved<dt*.22
 pivot_weight=move_toward(pivot_weight,1. if pivoting else 0.,dt*8.)
 if pivoting:pivot_phase=fposmod(pivot_phase+turned/PI,1.)
 if desired_speed>.1 and moved<.001:blocked_time+=dt
 else:blocked_time=0.
 if blocked_time>3. and record.role=="walking":point_index=(point_index+1)%path.size();wait_time=.6;blocked_time=0.
 pending_pose_dt+=dt;pending_pose_distance+=moved
 var distance:float=game.player.position.distance_to(position)if game!=null and game.player!=null else 0.;var interval:float=.10 if distance>35. else .05 if distance>18. else 0.
 if pending_pose_dt>=interval:
  pose(clock,pending_pose_distance>pending_pose_dt*.018);pending_pose_dt=0.;pending_pose_distance=0.
 last_position=position
# An actor on a balcony or a floor below cannot block this path.
func person_blocks_path(other_position: Vector3, direction: Vector3, radius: float) -> bool:
 var relative := other_position - position
 if absf(relative.y) > 0.90:
  return false
 var planar := Vector2(relative.x, relative.z)
 return planar.length_squared() < radius * radius and planar.dot(Vector2(direction.x, direction.z)) > .15

func steer_past(forward:Vector3,dt:float)->Vector3:
 # Each walker keeps right when two opposing paths overlap. Test the side lane
 # against architecture first, leaving narrow aisles to the normal yielding rule.
 if clock>=pass_check_at:
  pass_check_at=clock+.14
  pass_request=0.
  var right:=forward.cross(Vector3.UP)
  for peer in get_tree().get_nodes_in_group("mall_shopper"):
   if peer==self or not is_instance_valid(peer) or not peer.enabled or not peer.is_visible_in_tree():continue
   var delta:Vector3=peer.global_position-global_position
   var along:=delta.dot(forward)
   if absf(delta.y)>.85 or along<.10 or along>2.6 or absf(delta.dot(right))>.84:continue
   if forward.dot(-peer.global_basis.z)>.1:continue
   var side:float=-1. if delta.dot(right)>.16 else 1.
   if not test_move(global_transform.translated(Vector3.UP*.035),right*.49*side):
    pass_request=side*clampf((2.7-along)*.78,.20,.85)
    break
 pass_amount=move_toward(pass_amount,pass_request,dt*2.5)
 return (forward+forward.cross(Vector3.UP)*pass_amount).normalized()

func nearby_people_speed_factor(direction: Vector3) -> float:
 if game == null:
  return 1.0
 if game.player != null and person_blocks_path(game.player.position, direction, 1.05):
  return .15
 if game.shoppers_v18 != null:
  for other in game.shoppers_v18.actors:
   if other != self and other.enabled and person_blocks_path(other.position, direction, 1.0):
    return .35
 return 1.0

func leg_pose(side:int,foot_y:float,foot_z:float,hip_y:float,hip_shift:float,pelvis:Quaternion,toe_pitch:float)->void:
 # The ankle is 35mm in front of the shin's axis in the actual street rig.
 var shin_rest:=Vector2(.44,.035)
 var thigh_length:=.45
 var shin_length:=shin_rest.length()
 # Express the planted ankle in the rotated pelvis' frame before solving the knee.
 # This allows upper-body counterrotation/forward lean without dragging either shoe.
 var bind_hip:Vector3=rig.get_bone_rest(5+side*2).origin
 var foot:=Vector3(bind_hip.x,foot_y,foot_z)
 var relative:=pelvis.inverse()*(foot-Vector3(hip_shift,hip_y,0.))-bind_hip
 var roll:=atan2(relative.x,-relative.y)
 foot_y=hip_y-Vector2(relative.y,relative.x).length()
 foot_z=relative.z
 var target:=Vector2(foot_y-hip_y,foot_z)
 var distance:=minf(target.length(),thigh_length+shin_length-.0001)
 var along:=(thigh_length*thigh_length-shin_length*shin_length+distance*distance)/(2.*distance)
 var radius:=sqrt(maxf(0.,thigh_length*thigh_length-along*along))
 var axis:=target.normalized()
 var knee:=Vector2(hip_y,0.)+axis*along+Vector2(-axis.y,axis.x)*radius
 var hip:=atan2(-knee.y,hip_y-knee.x)
 var shin:=atan2(knee.y-foot_z,knee.x-foot_y)-shin_rest.angle()-hip
 var balance:=Quaternion(Vector3.BACK,roll)
 rig.set_bone_pose_rotation(5+side*2,balance*Quaternion(Vector3.RIGHT,hip))
 rig.set_bone_pose_rotation(6+side*2,Quaternion(Vector3.RIGHT,shin))
 rig.set_bone_pose_rotation(10+side,(pelvis*balance*Quaternion(Vector3.RIGHT,hip+shin)).inverse()*Quaternion(Vector3.RIGHT,toe_pitch))
func set_capsule_pose(height:float, forward_offset:float)->void:
 if shape_node==null:return
 var capsule:=shape_node.shape as CapsuleShape3D
 var point:=Vector3(0,height*.5,forward_offset)
 if not is_equal_approx(capsule.height,height):capsule.height=height
 if not shape_node.position.is_equal_approx(point):shape_node.position=point
func pose(t:float,moving:bool)->void:
 # super.setup dispatches here before the v19 mesh/rig replacement; stay safe.
 if record.is_empty() or visual==null:return
 var b=update_activity();var sitting:bool=activity in["seated","seated_static"];var weight:float=1. if sitting else smoothstep(0.,1.35,activity_time)if activity=="sit_down"else 1.-smoothstep(0.,1.35,activity_time)if activity=="stand_up"else 0.;seated_weight=weight
 var pivoting:=pivot_weight>.25 and weight<.01 and motion_weight<.55
 var clip_name:String=b.clip
 if clip_name=="Walk" and not moving:clip_name="Idle"
 if pivoting and clip_name in ["Walk","Idle"]:clip_name="Pivot"
 var clip_phase:=pivot_phase if clip_name=="Pivot" else gait_phase
 if cast_visual!=null:
  if activity=="conversation":clip_name="Talk"
  set_capsule_pose(lerpf(1.65,1.32,weight),cast_visual.seat_back*weight)
  cast_visual.sample(clip_name,activity_time,clip_phase,maxf(pending_pose_dt,1./60.),weight)
  if record.get("uses_stairs",false) and is_inside_tree() and Engine.is_in_physics_frame():cast_visual.follow_steps(self,global_position.y)
  return
 if rig==null and proxy!=null:
  if bool(record.get("female_reference",false)) or not studio_cut.is_empty():set_capsule_pose(lerpf(1.65,1.32,weight),.42*weight)
  elif bool(record.get("seat_cycle",false)):proxy_pivot.position.z=.42*weight
  proxy.sample(clip_name,activity_time,clip_phase,activity=="conversation")
  return
 if rig==null:return
 acting.update(self,maxf(.016,pending_pose_dt))
 if female!=null or studio_visual!=null:
  set_capsule_pose(lerpf(1.65,1.32,weight),.42*weight)
  var clip:=clip_name
  var performer:Node3D=female if female!=null else studio_visual
  performer.pose(clip,activity_time,clip_phase,maxf(pending_pose_dt,.016667),pending_pose_distance/visual.scale.y,frozen)
  if gestures!=null:
   var close_enough:bool=game==null or game.player==null or position.distance_squared_to(game.player.position)<22.*22.
   gestures.active=close_enough
   if close_enough:
    gestures.performance=activity;gestures.clock=t
    gestures.walking=motion_weight*(1.-weight)
    gestures.stride=gait_phase
    if studio_face!=null:
     var phase:=t+float(record.phase)
     var eyelids:=fmod(phase,3.6+fmod(float(record.phase),1.2))
     var blink:float=sin(PI*eyelids/.16) if eyelids<.16 else 0.
     studio_face.set_blend_shape_value(0,blink)
     studio_face.set_blend_shape_value(1,.30*acting.interest)
     studio_face.set_blend_shape_value(2,.29*acting.speak)
  return
 for i in range(12):rig.set_bone_pose_rotation(i,Quaternion.IDENTITY);rig.set_bone_pose_position(i,rig.get_bone_rest(i).origin)
 visual.position.z=.42*weight if bool(record.get("seat_cycle",false))else 0.
 var standing_hip:=.935+.006*sin(t*1.12+float(record.phase))*(1.-motion_weight)
 standing_hip=lerpf(standing_hip,.893+.064*pow(sin(gait_phase*TAU),2.),motion_weight)
 var hip_y:float=lerpf(standing_hip,(float(record.get("seat_height",.49))+.075)/visual.scale.y,weight)
 var hip_shift:float=lerpf(.005*sin(t*.57+float(record.phase)),-.017*sin(gait_phase*TAU),motion_weight)*(1.-weight)
 var shoulder_turn:float=.066*cos(gait_phase*TAU)*motion_weight
 var pelvis:=Quaternion(Vector3.UP,shoulder_turn)*Quaternion(Vector3.RIGHT,-.061*motion_weight-.039*acting.reach)*Quaternion(Vector3.BACK,-.018*sin(gait_phase*TAU)*motion_weight)
 rig.set_bone_pose_position(0,rig.get_bone_rest(0).origin+Vector3(hip_shift,hip_y-.97,0))
 rig.set_bone_pose_rotation(0,pelvis)
 for side in range(2):
  var phase:float=fmod(gait_phase+side*.5,1.);foot_phase[side]=phase;var foot_y:float=.08;var foot_z:float=0.
  var ankle:=Gait.ankle(phase)
  foot_z=ankle.x;foot_y+=ankle.y
  foot_z*=motion_weight*(1.-weight)
  foot_y=lerpf(.08,foot_y,motion_weight*(1.-weight))
  if pivot_weight>0. and weight<.01:
   var swivel:=Gait.pivot_ankle(fposmod(pivot_phase+side*.5,1.))
   foot_z=lerpf(foot_z,swivel.x,pivot_weight)
   foot_y=lerpf(foot_y,.08+swivel.y,pivot_weight)
  foot_z=lerpf(foot_z-.035,-.41,weight)
  var swing_phase:=clampf((phase-Gait.STANCE)/(1.-Gait.STANCE),0.,1.)
  var toe_pitch:float=-.19*sin(swing_phase*TAU)*sin(swing_phase*PI)*motion_weight*(1.-weight)*(1.-pivot_weight)
  leg_pose(side,foot_y,foot_z,hip_y,hip_shift,pelvis,toe_pitch)
 var arm_swing:=cos((gait_phase-.045)*TAU)*motion_weight*(1.-weight)
 for side in 2:
  var direction:=1. if side==1 else -1.
  var swing:=direction*arm_swing
  rig.set_bone_pose_rotation(1+side*2,Quaternion(Vector3.RIGHT,.31*swing+weight*.25)*Quaternion(Vector3.BACK,-direction*(.282+.014*absf(swing))))
  rig.set_bone_pose_rotation(2+side*2,Quaternion(Vector3.RIGHT,weight*.75+(1.-weight)*(.085+.095*motion_weight+.14*maxf(0.,swing))))
 if activity=="browse":
  rig.set_bone_pose_rotation(3,Quaternion(Vector3.RIGHT,.10+.54*acting.reach)*Quaternion(Vector3.BACK,-.24))
  rig.set_bone_pose_rotation(4,Quaternion(Vector3.RIGHT,.18+.54*acting.reach))
 elif activity=="conversation":
  rig.set_bone_pose_rotation(3,Quaternion(Vector3.RIGHT,.10+.27*acting.palm)*Quaternion(Vector3.BACK,-.28-.18*acting.palm))
  rig.set_bone_pose_rotation(4,Quaternion(Vector3.RIGHT,.25+.72*acting.palm))
 elif activity=="information":
  rig.set_bone_pose_rotation(1,Quaternion(Vector3.RIGHT,.21)*Quaternion(Vector3.BACK,.24))
  rig.set_bone_pose_rotation(2,Quaternion(Vector3.RIGHT,.64+.10*sin(t*.55+float(record.phase))))
 elif weight>.9:
  var lean:=.5+.5*sin(t*.34+float(record.phase))
  rig.set_bone_pose_rotation(2,Quaternion(Vector3.RIGHT,.73+.21*lean))
  rig.set_bone_pose_rotation(4,Quaternion(Vector3.RIGHT,.66+.19*(1.-lean)))
 # Counter-rotate the head slightly against the shoulders at each passing step.
 rig.set_bone_pose_rotation(9,Quaternion(Vector3.UP,acting.yaw-shoulder_turn*.65)*Quaternion(Vector3.RIGHT,-acting.pitch+.032*motion_weight))
 var blink_clock:=fmod(t+float(record.phase),4.2+fmod(float(record.phase),1.1))
 var eye_open:float=1.-.90*sin(PI*blink_clock/.16) if blink_clock<.16 else 1.
 for eye in street_eyes:eye.scale.y=eye_open
