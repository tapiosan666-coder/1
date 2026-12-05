extends Node3D
## One local visitor shares the real public stairs. A route is activated only
## after its arrival floor has physics support. Logical search IDs stay separate.
const Actor=preload("res://shopper_actor_v20.gd")
const Stream=preload("res://resource_queue_v40.gd")
const Cast=preload("res://assets/characters/performer.gd")
var game
var routes:Array=[]
var actor:CharacterBody3D
var resource:PackedScene
var pending:=""
var elapsed:=0.
var active_route:Dictionary
func setup(g)->void:
	game=g
	for r:Dictionary in g.read_json("res://source/physical-routes-v11.json"):
		if r.kind=="two-flight physical stair support" and str(r.id).ends_with("-UP"):routes.append(r)
func xyz(a:Array)->Vector3:return Vector3(a[0],a[1],a[2])
func _physics_process(dt:float)->void:
	if not game or not is_instance_valid(game.player):return
	elapsed+=dt
	if elapsed<.35:return
	elapsed=0.
	var eye:Vector3=game.player.position
	if actor:
		if not game.shoppers_v18.enabled or eye.distance_squared_to(actor.position)>27.*27.:
			actor.queue_free();actor=null;active_route={}
		return
	if not game.shoppers_v18.enabled or Cast.use_original():return
	for r:Dictionary in routes:
		var start:=xyz(r.points[1])
		if absf(eye.y-start.y)>1.7 or eye.distance_squared_to(start)>15.*15.:continue
		var id:String="Attendant-"+r.id
		var path:=Cast.scene_path(Cast.wardrobe(id))
		if pending!=path:
			if resource==null and not pending.is_empty():Stream.abandon(pending)
			resource=null;pending=path
			if Stream.request(path,"PackedScene")!=OK:pending=""
			return
		if resource==null:
			if Stream.status(path)==ResourceLoader.THREAD_LOAD_FAILED:
				Stream.abandon(pending);pending="";return
			if Stream.status(path)!=ResourceLoader.THREAD_LOAD_LOADED:return
			resource=Stream.take(path)
		var hit=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start+Vector3.UP*.3,start-Vector3.UP*.24,1))
		if hit.is_empty():return
		active_route=r
		var points:Array=r.points.slice(1,r.points.size()-1)
		var inbound:=points.duplicate();inbound.reverse()
		points.append_array(inbound.slice(1,inbound.size()-1))
		var facing:=xyz(points[1])-start
		actor=Actor.new()
		add_child(actor)
		actor.setup_streamed(game,{"id":id,"wing":r.id.left(1),"floor":"","role":"walking","p":points[0],"path":points,"phase":.4,"style":1,"speed":.88,"yaw":atan2(-facing.x,-facing.z),"uses_stairs":true,"step_flights":[r.points[2],r.points[3],r.points[5],r.points[6]]},false)
		actor.point_index=1
		return
func _exit_tree()->void:
	if resource==null and not pending.is_empty():Stream.abandon(pending)
