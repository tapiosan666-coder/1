extends SceneTree
## Exercises the production controller and its collision shapes in an isolated physical corridor.
class Corridor extends Node3D:
 var player:CharacterBody3D
class Hunt extends Node:
 signal returned_to_explore
 var active:=true
 var run:Dictionary={"won":false,"upgrades":{"cart":1,"slide":1,"air_dash":1,"hook":1}}
 func active_play()->bool:return true
 func status(_message:String)->void:pass
var world:=Corridor.new()
var hunt:=Hunt.new()
var motion
var player
var observations:Dictionary={}
func _initialize()->void:call_deferred("run_test")
func box(pos:Vector3,size:Vector3)->StaticBody3D:
 var p:=StaticBody3D.new();var c:=CollisionShape3D.new();var b:=BoxShape3D.new();b.size=size;c.shape=b;p.add_child(c);p.position=pos;world.add_child(p);return p
func tick(n:int)->void:
 for i in n:await physics_frame
func key(code:Key,down:bool)->void:
 var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=down;Input.parse_input_event(e)
 await process_frame
func tap(code:Key)->void:
 await key(code,true);await key(code,false)
func log_test(k:String,ok:bool,data:Dictionary={})->void:
 observations[k]={"pass":ok,"data":data};print(k," ",ok," ",data)
func run_test()->void:
 root.add_child(world);root.add_child(hunt);box(Vector3(0,-.5,0),Vector3(24,1,48))
 player=load("res://player.gd").new();world.player=player;world.add_child(player);player.position=Vector3(0,.05,6)
 player.hunt_jump_enabled=true;player.hunt_air_jump=true
 motion=load("res://field_mobility_v39.gd").new();world.add_child(motion);motion.setup(world,hunt)
 await tick(12)
 await key(KEY_W,true);await tick(40);await tap(KEY_CTRL);await tick(5)
 log_test("running_slide_lowers_physical_capsule",motion.crouched and player.get_child(0).shape.height<1.3 and player.velocity.length()>4.)
 await key(KEY_W,false)
 var roof:=box(player.position+Vector3(0,1.60,-2),Vector3(5,.20,8));await tick(75)
 log_test("cannot_stand_through_low_ceiling",motion.crouched and not motion.can_stand())
 roof.queue_free();await tick(20);log_test("standing_clearance_restored",not motion.crouched and player.get_child(0).shape.height>1.7)
 await tap(KEY_SPACE);await tick(8);var first:float=player.position.y;await tap(KEY_SPACE);await tick(4);var second:float=player.position.y
 log_test("jump_and_second_impulse",first>.25 and second>first and player.used_air_jump,{"first_y":first,"second_y":second})
 await tap(KEY_C);await tick(3);log_test("air_dash",motion.air_dashed and player.hunt_boost.length()>9.)
 await tick(110);await tap(KEY_B);await tick(5);log_test("cart_with_ground_support",motion.cart_on and motion.cart.visible)
 var stop:=box(player.to_global(Vector3(0,.55,-.75)),Vector3(1.05,1.10,.54));await tick(8)
 log_test("cart_retires_at_obstruction",not motion.cart_on and not motion.cart.visible)
 stop.queue_free();await tick(6)
 var broken:int=0
 for r:Dictionary in observations.values():
  if not r["pass"]:broken+=1
 var f:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);f.store_string(JSON.stringify({"method":"Godot 4.6.3 production player / isolated physical test corridor / simulated key inputs","failures":broken,"tests":observations}," "));f.close()
 quit(1 if broken else 0)
