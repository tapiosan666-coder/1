extends Node3D
var game
var hunt
var cart:Node3D
var cart_on:=false
var slide_time:=0.
var dash_time:=0.
var rest:=0.
var air_dashed:=false
var thrust:=Vector3.ZERO
var tow:=Vector3.INF
var cable:MeshInstance3D
var rig:CharacterBody3D
var cart_volume:=BoxShape3D.new()
var floor_capsule:=CapsuleShape3D.new()
var crouched:=false
var last_floor:=true

func setup(g,identity)->void:
 game=g;hunt=identity;rig=g.player;cart_volume.size=Vector3(.60,.88,.78)
 floor_capsule.height=1.8;floor_capsule.radius=.30
 cable=MeshInstance3D.new();var line:=CylinderMesh.new();line.top_radius=.009;line.bottom_radius=.009;line.height=1.;line.radial_segments=8
 var mat:=StandardMaterial3D.new();mat.albedo_color=Color("#7dc0aa");mat.metallic=.58;line.material=mat
 cable.mesh=line;cable.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(cable);cable.hide()
 hunt.returned_to_explore.connect(clear)

func clear()->void:
 slide_time=0.;dash_time=0.;tow=Vector3.INF;cart_on=false;air_dashed=false
 rig.hunt_boost=Vector3.ZERO
 if cart!=null:cart.hide()
 cable.hide()
 update_crouch(false,.4)
 rig.hunt_cart_scale=1.

func can_stand()->bool:
 var q:=PhysicsShapeQueryParameters3D.new();q.shape=floor_capsule;q.collision_mask=1;q.exclude=[rig.get_rid()];q.transform.origin=rig.global_position+Vector3.UP*.928
 return game.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()

func update_crouch(wanted:bool,dt:float)->void:
 if wanted!=crouched and (wanted or can_stand()):
  var holder:CollisionShape3D=rig.get_child(0) if rig.get_child(0) is CollisionShape3D else null
  if holder!=null:
   var size:=1.26 if wanted else 1.80
   holder.shape.height=size;holder.position.y=size*.5;crouched=wanted
 rig.camera.position.y=move_toward(rig.camera.position.y,1.12 if crouched else 1.65,dt*3.4)

func raise_cart()->void:
 if cart==null:
  cart=load("res://assets/v39field/trolley.glb").instantiate();rig.add_child(cart);cart.position=Vector3(0,.015,-.70)
 cart_on=not cart_on;cart.visible=cart_on
 hunt.status("カートを押す   B で降りる" if cart_on else "カートを返しました")

func floor_below(p:Vector3)->bool:
 var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.55,p-Vector3.UP*.46,1,[rig.get_rid()])
 var hit:Dictionary=game.get_world_3d().direct_space_state.intersect_ray(q)
 return not hit.is_empty() and Vector3(hit.normal).y>.75

func cast_hook()->void:
 var eye:Vector3=rig.camera.global_position
 var dir:Vector3=-rig.camera.global_basis.z
 var probe:=PhysicsRayQueryParameters3D.create(eye,eye+dir*16.,1,[rig.get_rid()])
 var hit:Dictionary=game.get_world_3d().direct_space_state.intersect_ray(probe)
 if hit.is_empty() or Vector3(hit.normal).y<.76:
  hunt.status("3〜16 m 先の床に照準を合わせてください");return
 var at:Vector3=hit.position
 var from:=rig.global_position
 if not rig.is_on_floor() or absf(from.y-at.y)>.48 or from.distance_to(at)<3.:hunt.status("同じ階の通路を選んでください");return
 var finish:=at+(from-at).normalized()*.55
 var dif:=finish-from;dif.y=0
 if rig.test_move(rig.global_transform.translated(Vector3.UP*.04),dif):
  hunt.status("経路に障害物があります");return
 for i in range(1,ceili(dif.length()/.4)+1):
  if not floor_below(from+dif*minf(1.,i*.4/dif.length())):hunt.status("床が連続した通路を選んでください");return
 tow=finish;rest=2.2;cable.show()

func _input(e:InputEvent)->void:
 if hunt==null or not hunt.active_play() or not e is InputEventKey or not e.pressed or e.echo:return
 var u:Dictionary=hunt.run.upgrades
 if e.keycode==KEY_B and u.get("cart",0)>0:
  if not cart_on and (not rig.is_on_floor() or not rig.belt_id.is_empty()):return
  raise_cart()
 elif e.keycode==KEY_CTRL and u.get("slide",0)>0 and rig.is_on_floor() and rig.belt_id.is_empty() and not cart_on and rest<=0.:
  var flat:=Vector3(rig.velocity.x,0,rig.velocity.z)
  if flat.length()<1.2:return
  thrust=flat.normalized();slide_time=.66;rest=1.35
 elif e.keycode==KEY_C and u.get("air_dash",0)>0 and not rig.is_on_floor() and not air_dashed and not cart_on and rest<=0.:
  thrust=-rig.global_basis.z;thrust.y=0;thrust=thrust.normalized();dash_time=.29;air_dashed=true;rest=.55
 elif e.keycode==KEY_Z and u.get("hook",0)>0 and rig.belt_id.is_empty() and not cart_on and rest<=0.:
  cast_hook()
 else:return
 get_viewport().set_input_as_handled()

func _physics_process(dt:float)->void:
 if rig==null:return
 rig.hunt_boost=Vector3.ZERO;rig.hunt_cart_blocks=false
 if not hunt.active_play():
  if tow!=Vector3.INF or slide_time>0 or dash_time>0:
   tow=Vector3.INF;cable.hide();slide_time=0.;dash_time=0.
  if not hunt.active or hunt.run.won:
   cart_on=false
   if cart!=null:cart.hide()
  return
 rest=maxf(0.,rest-dt)
 if rig.is_on_floor():air_dashed=false
 if not rig.belt_id.is_empty():
  if cart_on:cart_on=false;cart.hide()
  slide_time=0.;dash_time=0.;tow=Vector3.INF;cable.hide()
 update_crouch(slide_time>0.,dt)
 if cart_on:
  rig.hunt_cart_scale=maxf(1.4,rig.hunt_cart_scale)
  var q:=PhysicsShapeQueryParameters3D.new();q.shape=cart_volume;q.transform=Transform3D(rig.global_basis,rig.to_global(Vector3(0,.48,-.70)));q.exclude=[rig.get_rid()];q.collision_mask=1
  var space:PhysicsDirectSpaceState3D=game.get_world_3d().direct_space_state
  rig.hunt_cart_blocks=not space.intersect_shape(q,1).is_empty() or not floor_below(rig.to_global(Vector3(0,0,-1.2)))
  # Fold away immediately if turning would push the basket inside a display or a parapet.
  if rig.hunt_cart_blocks:cart_on=false;cart.hide();hunt.status("狭い場所のためカートを返しました")
 if tow!=Vector3.INF:
  var p:=rig.global_position;var diff:=tow-p;diff.y=0
  if diff.length()<.10 or not floor_below(p) or rig.test_move(rig.global_transform.translated(Vector3.UP*.04),diff.normalized()*.27):
   tow=Vector3.INF;cable.hide()
  else:
   rig.hunt_boost=diff.normalized()*minf(11.,diff.length()/maxf(.001,dt))
   var a:Vector3=rig.camera.to_global(Vector3(.12,-.15,-.24));var b:=tow+Vector3.UP*.1
   var up:=(b-a).normalized();var right:=up.cross(Vector3.RIGHT).normalized()
   if right.length_squared()<.5:right=up.cross(Vector3.FORWARD).normalized()
   cable.global_transform=Transform3D(Basis(right,up,right.cross(up)).scaled_local(Vector3(1,a.distance_to(b),1)),(a+b)*.5)
 elif dash_time>0.:
  dash_time=maxf(0.,dash_time-dt);rig.hunt_boost=thrust*10.6
 elif slide_time>0.:
  slide_time=maxf(0.,slide_time-dt)
  if floor_below(rig.global_position+thrust*.50):rig.hunt_boost=thrust*lerpf(4.3,9.5,slide_time/.66)
  else:slide_time=0.
