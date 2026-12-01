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
const ES_MOTION=preload("res://escalator_motion_v33.gd")
func _ready()->void:
 physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_ON
 floor_snap_length=.45
 floor_constant_speed=true
 floor_max_angle=deg_to_rad(38)
 var shape=CollisionShape3D.new()
 var capsule=CapsuleShape3D.new();capsule.radius=.3;capsule.height=1.8
 shape.shape=capsule;shape.position.y=.9;add_child(shape)
 camera=Camera3D.new();camera.position.y=1.65;camera.fov=75;camera.near=.08;camera.far=800
 add_child(camera);camera.current=true
func reset_motion_state()->void:
 walk_intent_velocity=Vector3.ZERO;velocity=Vector3.ZERO;auto_active=false;belt_id="";hunt_jump_queued=false;used_air_jump=false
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
 if global_position.distance_to(previous)>1.:walk_intent_velocity=Vector3.ZERO
 previous=global_position;ticks+=1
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
  var x=float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
  var z=float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))
  var wanted:Vector3=global_basis*Vector3(x,0,z).normalized()*(7.0*hunt_sprint_scale if Input.is_physical_key_pressed(KEY_SHIFT) else 4.3)*hunt_cart_scale
  walk_intent_velocity=walk_intent_velocity.move_toward(wanted,(16. if wanted.length()<walk_intent_velocity.length()else 12.)*dt)
  motion=walk_intent_velocity
 if auto_active or not input_enabled:walk_intent_velocity=Vector3.ZERO
 if input_enabled and not auto_active and hunt_jump_enabled:
  if hunt_boost!=Vector3.ZERO:motion=hunt_boost
  elif hunt_cart_blocks and motion.dot(-global_basis.z)>0.:motion=Vector3.ZERO
 velocity.x=motion.x;velocity.z=motion.z
 velocity.y=-1.0 if is_on_floor() else max(velocity.y-20*dt,-30)
 # Conveyor follows an actual collidable inclined support, not teleportation.
 belt_id=""
 var on_es_support:bool=false
 for e:Dictionary in escalators:
  var c=Vector3(e.c[0],0,e.c[2]);var u=Vector3(e.u[0],0,e.u[1]);var delta=global_position-c
  var s=delta.dot(u);var lateral=delta.dot(Vector3(-u.z,0,u.x));var lo=float(e.low_y);var hi=float(e.high_y)
  var half=float(e.run_m)*.5;var height=lerp(lo,hi,clamp((s+half)/float(e.run_m),0.0,1.0))
  if abs(lateral)<1.2 and s>=-half-1.45 and s<=half+1.45 and abs(global_position.y-height)<.55:on_es_support=true
  if belt_enabled and abs(lateral)<.65 and s>=-half-1.45 and s<=half+1.45 and abs(global_position.y-height)<.55:
   var sign_dir=1.0 if e.direction=="UP" else -1.0
   var slope=float(e.rise_m)/float(e.run_m)
   var on_incline:bool=s>=-half and s<=half
   var ground_speed=ES_MOTION.ground_speed(float(e.rise_m),float(e.run_m)) if on_incline else ES_MOTION.SURFACE_SPEED
   var conveyor=u*(ground_speed*sign_dir)
   velocity.x+=conveyor.x;velocity.z+=conveyor.z
   if is_on_floor():
    var active_slope=slope if on_incline else 0.0
    velocity.y=(velocity.x*u.x+velocity.z*u.z)*active_slope
   # Rise comes from slope contact via move_and_slide. Gravity / snap retains contact.
   belt_id=e.id;break
 # A capsule otherwise catches on a tread-to-landing lip. Sweep up/forward/down only when grounded.
 var flat_motion=Vector3(velocity.x,0,velocity.z)*dt
 if not on_es_support and is_on_floor() and flat_motion.length()>.001 and test_move(global_transform,flat_motion):
  var raised=global_transform;raised.origin.y+=.22
  if not test_move(global_transform,Vector3.UP*.22) and not test_move(raised,flat_motion):
   var down=KinematicCollision3D.new();var next=raised;next.origin+=flat_motion
   if test_move(next,Vector3.DOWN*.25,down) and down.get_normal().dot(Vector3.UP)>.75:
    move_and_collide(Vector3.UP*.22)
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
 # Godot skips automatic floor snap while projected velocity points up.
 # The handrail and guard collisions still govern position; snap only checks
 # for authored support immediately below a capsule over a flight.
 if on_es_support and not is_on_floor():apply_floor_snap()
 landed=is_on_floor()
