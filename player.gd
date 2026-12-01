extends CharacterBody3D
var camera:Camera3D
var look_sensitivity:=1.0
var inverted_y:=false
var input_enabled:bool=true
var auto_target:Vector3
var auto_active:bool=false
var auto_speed:float=5.0
var tracking_target:=Vector3.INF
var check_position:=Vector3.ZERO
var stalled_time:=0.
var recovery_time:=0.
var previous:Vector3
var ticks:int=0
var landed:bool=false
var hunt_jump_queued := false
var used_air_jump := false
var hunt_jump_enabled := false
var hunt_air_jump := false
var hunt_sprint_scale := 1.0
var hunt_cart_scale := 1.0
var hunt_cart_blocks := false
var hunt_boost := Vector3.ZERO
var escalators:Array=[]
var belt_enabled:bool=true
var belt_id:String=""
var walk_intent_velocity:Vector3=Vector3.ZERO
const WALK_SPEED := 1.80
const SPRINT_SPEED := 7.0
const WALK_ACCEL := 8.0
const RUN_ACCEL := 12.0
const BRAKE_ACCEL := 18.0
const SPRINT_BRAKE_ACCEL := 40.0
const BODY_RADIUS := .30
const MAX_STEP_HEIGHT := .20
const EYE_HEIGHT := 1.65

# Applied only to grounded, discrete risers; slopes and conveyors keep their native interpolation.
var step_eye_offset := 0.0
var eye_base_height := EYE_HEIGHT
var last_eye_height := EYE_HEIGHT
var foot_travel := 0.0
var travel_speed := 0.0

const ES_MOTION=preload("res://escalator_motion_v33.gd")
func _ready()->void:
 physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_ON
 floor_snap_length=.45
 floor_constant_speed=true
 floor_max_angle=deg_to_rad(38)
 var shape=CollisionShape3D.new()
 var capsule=CapsuleShape3D.new();capsule.radius=BODY_RADIUS;capsule.height=1.8
 shape.shape=capsule;shape.position.y=.9;add_child(shape)
 camera=Camera3D.new();camera.position.y=EYE_HEIGHT;camera.fov=75;camera.near=.08;camera.far=800
 add_child(camera);camera.current=true
func reset_motion_state()->void:
 walk_intent_velocity=Vector3.ZERO;velocity=Vector3.ZERO;auto_active=false;belt_id="";hunt_jump_queued=false;used_air_jump=false
 tracking_target=Vector3.INF
 foot_travel=0.
 travel_speed=0.
 clear_step_eye()
func _unhandled_input(e:InputEvent)->void:
 if not input_enabled:return
 if hunt_jump_enabled and e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_SPACE:
  hunt_jump_queued = true
 if e is InputEventMouseButton and e.pressed:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
 if e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 if e is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
  # Keep the same angular response in physical pixels at every resolution.
  var factor:=.0022*look_sensitivity
  rotate_y(-e.screen_relative.x*factor)
  camera.rotation.x=clampf(camera.rotation.x+e.screen_relative.y*factor*(1. if inverted_y else -1.),-1.4,1.4)
func _physics_process(dt:float)->void:
 if global_position.distance_squared_to(previous)>1.0:
  walk_intent_velocity=Vector3.ZERO
  clear_step_eye()
 previous=global_position;ticks+=1
 var grounded_before := is_on_floor()
 var began := global_position
 var motion=Vector3.ZERO
 if auto_active:
  var d=auto_target-global_position;d.y=0
  if tracking_target!=auto_target:
   tracking_target=auto_target
   check_position=global_position
   stalled_time=0.
   recovery_time=0.
  elif global_position.distance_squared_to(check_position)>.0064:
   check_position=global_position
   stalled_time=0.
  else:
   stalled_time+=dt
  # At a stair crest the capsule can rest against the landing when a slow
  # guided walk keeps applying a downward component. Resume at walking pace.
  if stalled_time>.22 and is_on_floor() and auto_target.y-global_position.y>.06:
   recovery_time=.45
   stalled_time=0.
  var pace:=maxf(auto_speed,4.3) if recovery_time>0. else auto_speed
  recovery_time=maxf(0.,recovery_time-dt)
  if d.length()>.06:motion=d.normalized()*min(pace,d.length()/dt)
 elif input_enabled:
  var axes := Vector2(
   float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),
   float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))).normalized()
  var sprinting := Input.is_physical_key_pressed(KEY_SHIFT)
  var pace := SPRINT_SPEED*hunt_sprint_scale if sprinting else WALK_SPEED
  var wanted := global_basis * Vector3(axes.x, 0., axes.y) * pace * hunt_cart_scale
  var accel := RUN_ACCEL if sprinting else WALK_ACCEL
  # Reversals and key releases shed momentum before taking the next stride.
  if wanted.length_squared() < walk_intent_velocity.length_squared():
   var run_fraction:=clampf(inverse_lerp(WALK_SPEED,SPRINT_SPEED,walk_intent_velocity.length()),0.,1.)
   accel=lerpf(BRAKE_ACCEL,SPRINT_BRAKE_ACCEL,run_fraction)
  elif not walk_intent_velocity.is_zero_approx():
   var alignment:=clampf(wanted.normalized().dot(walk_intent_velocity.normalized()),0.,1.)
   accel=lerpf(BRAKE_ACCEL,accel,alignment)
  walk_intent_velocity=walk_intent_velocity.move_toward(wanted,accel*dt)
  motion=walk_intent_velocity
 if auto_active or not input_enabled:walk_intent_velocity=Vector3.ZERO
 if input_enabled and not auto_active and hunt_jump_enabled:
  if hunt_boost!=Vector3.ZERO:motion=hunt_boost
  elif hunt_cart_blocks and motion.dot(-global_basis.z)>0.:motion=Vector3.ZERO
 velocity.x=motion.x;velocity.z=motion.z
 # Floor snapping already follows a descending surface. A permanent downward
 # speed can penetrate a resting floor and cancel a jump on the next tick.
 velocity.y=0.0 if grounded_before else max(velocity.y-20*dt,-30)
 # Conveyor follows an actual collidable inclined support, not teleportation.
 belt_id=""
 var on_es_support:bool=false
 var conveyor_motion:=Vector3.ZERO
 for e:Dictionary in escalators:
  var low:float=e.low_y
  var high:float=e.high_y
  if global_position.y<low-.55 or global_position.y>high+.55:continue
  var u:=Vector3(e.u[0],0.,e.u[1])
  var offset:=global_position-Vector3(e.c[0],0.,e.c[2])
  var s:=offset.dot(u)
  var lateral:=offset.dot(Vector3(-u.z,0.,u.x))
  var run:float=e.run_m
  var half:=run*.5
  if absf(lateral)>=1.2 or s < -half-1.45 or s>half+1.45:continue
  var height:=lerpf(low,high,clampf((s+half)/run,0.,1.))
  if absf(global_position.y-height)>=.55:continue
  on_es_support=true
  if belt_enabled and absf(lateral)<.65:
   var sign_dir=1.0 if e.direction=="UP" else -1.0
   var slope=float(e.rise_m)/float(e.run_m)
   var on_incline:bool=s>=-half and s<=half
   var ground_speed=ES_MOTION.ground_speed(float(e.rise_m),float(e.run_m)) if on_incline else ES_MOTION.SURFACE_SPEED
   var conveyor=u*(ground_speed*sign_dir)
   conveyor_motion=conveyor
   velocity.x+=conveyor.x;velocity.z+=conveyor.z
   if is_on_floor():
    var active_slope=slope if on_incline else 0.0
    # The toe of the capsule reaches a slope before its centre passes the
    # drawn comb. Use the actual supporting tread plane at either seam.
    if absf(absf(s)-half)<=BODY_RADIUS:
     var support_normal:=get_floor_normal()
     if support_normal.y>.75:
      var contact_grade:float=-support_normal.dot(u)/support_normal.y
      if contact_grade>=-.02 and contact_grade<=slope+.035:
       active_slope=clampf(contact_grade,0.,slope)
    velocity.y=(velocity.x*u.x+velocity.z*u.z)*active_slope
   # Rise comes from slope contact via move_and_slide. Gravity / snap retains contact.
   belt_id=e.id;break
 var flat_motion := Vector3(velocity.x,0.,velocity.z)*dt
 var regular_floor_angle:=floor_max_angle
 if not on_es_support and grounded_before and flat_motion.length_squared()>0.000001 and is_low_riser(flat_motion):
  floor_max_angle=deg_to_rad(75.0)
 if is_on_floor():
  used_air_jump = false
 if hunt_jump_queued and input_enabled and hunt_jump_enabled and not auto_active and not on_es_support:
  if is_on_floor():
   velocity.y = 7.0
  elif hunt_air_jump and not used_air_jump:
   velocity.y = 7.0
   used_air_jump = true
 hunt_jump_queued = false
 move_and_slide()
 floor_max_angle=regular_floor_angle
 # Godot skips automatic floor snap while projected velocity points up.
 # The handrail and guard collisions still govern position; snap only checks
 # for authored support immediately below a capsule over a flight.
 if on_es_support and not is_on_floor():apply_floor_snap()
 landed=is_on_floor()
 var moved := global_position-began
 # Sound follows meters actually covered by the player's feet. Standing on a belt
 # or pushing into a display does not consume a stride.
 foot_travel=0.
 travel_speed=0.
 if landed and input_enabled and not auto_active and hunt_boost.is_zero_approx() and not walk_intent_velocity.is_zero_approx():
  var planar := Vector2(moved.x-conveyor_motion.x*dt,moved.z-conveyor_motion.z*dt)
  var intent_direction := Vector2(walk_intent_velocity.x,walk_intent_velocity.z).normalized()
  foot_travel=clampf(planar.dot(intent_direction),0.,walk_intent_velocity.length()*dt)
  travel_speed=foot_travel/dt
 update_step_eye(moved, grounded_before and landed and not on_es_support, dt)

func is_low_riser(flat_motion:Vector3)->bool:
 if not test_move(global_transform,flat_motion):
  return false
 # The rounded sole touches a stair corner before it reaches the horizontal
 # top. Accept the corner as ground for one tick only if there is a walkable
 # tread under the leading foot and enough clearance for the whole capsule.
 var foot := global_position+flat_motion+flat_motion.normalized()*BODY_RADIUS
 var q:=PhysicsRayQueryParameters3D.create(foot+Vector3.UP*(MAX_STEP_HEIGHT+.01),foot+Vector3.UP*.002,collision_mask,[get_rid()])
 var hit:=get_world_3d().direct_space_state.intersect_ray(q)
 if hit.is_empty() or Vector3(hit.normal).dot(Vector3.UP)<.85:
  return false
 var rise:float=hit.position.y-global_position.y
 if rise<=.002 or rise>MAX_STEP_HEIGHT:
  return false
 var lift:=Vector3.UP*(rise+safe_margin)
 return not test_move(global_transform,lift) and not test_move(global_transform.translated(lift),flat_motion)

func clear_step_eye()->void:
 if is_instance_valid(camera) and step_eye_offset!=0. and is_equal_approx(camera.position.y,last_eye_height):
  camera.position.y=eye_base_height
 step_eye_offset=0.
 if is_instance_valid(camera):
  eye_base_height=camera.position.y
  last_eye_height=eye_base_height

func update_step_eye(moved:Vector3,grounded_step:bool,dt:float)->void:
 # Honor eye positions set by transfer poses and validation cameras.
 if not is_equal_approx(camera.position.y,last_eye_height):
  eye_base_height=camera.position.y
  step_eye_offset=0.
 var horizontal:=Vector2(moved.x,moved.z).length()
 if grounded_step and horizontal>0.0001 and absf(moved.y)>.008 and absf(moved.y)>horizontal*.28:
  step_eye_offset=clampf(step_eye_offset-moved.y,-MAX_STEP_HEIGHT,MAX_STEP_HEIGHT)
 step_eye_offset=move_toward(step_eye_offset,0.,1.05*dt)
 last_eye_height=eye_base_height+step_eye_offset
 camera.position.y=last_eye_height
