extends Node
const Budget=preload("res://stream_budget_v40.gd")
var walk_cursor:=0
## One budget for the seven public art installations. Residency is bounded to the approach and destination.
const DESCRIPTOR := "res://assets/v40/gallery/index.json"
const POLICY := {
 "Rivora":[439.,-8.3,59.,78.,-2.9,2.9,-4.9,4.9],
 "Suvel":[474.5,-6.4,59.,78.,-2.9,2.9,-4.9,4.9],
 "Terrune":[184.1,-39.4,59.,78.,-2.9,2.9,-4.9,4.9],
 "Courtyard":[-126.,-360.,80.,92.,-2.9,2.9,-4.9,4.9],
 "A_West":[328.,-60.,94.,119.,-8.,8.,-10.,10.],
 "B_Time":[-10.5,27.,64.,79.,-5.9,5.9,-5.9,5.9],
 "C_Promenade":[-69.478,-208.286,100.,126.,-1.,8.,-1.,8.]
}
var parts: Dictionary
var rooms: Dictionary
var pending: Dictionary
var bad: Dictionary
var staged: Dictionary
var game
var last_frame := -1
var used_usec := 0
var max_unit_usec := 0
var starts := 0
var mounts := 0
var failures := 0
var last_minute := -1
var hands: Dictionary
const FRAME_USEC := 1100
func setup(scene:Node)->void:
 game=scene
 parts=JSON.parse_string(FileAccess.get_file_as_string(DESCRIPTOR)).groups
func within(id:String,p:Vector3,keep:bool,lookahead:float=0.)->bool:
 var rule:Array=POLICY[id]
 var radius:=float(rule[3 if keep else 2])+lookahead
 return p.y>float(rule[6 if keep else 4]) and p.y<float(rule[7 if keep else 5]) and Vector2(p.x-rule[0],p.z-rule[1]).length_squared()<radius*radius
func available_budget(deadline:int)->int:
 var frame:=Engine.get_process_frames()
 if frame!=last_frame:
  used_usec=0;last_frame=frame
 return mini(deadline,Time.get_ticks_usec()+maxi(0,FRAME_USEC-used_usec))
func done(id:String)->bool:
 return rooms.has(id) and rooms[id].cursor==parts[id].size()
func reserve(id:String)->Dictionary:
 if not rooms.has(id):
  var holder:=Node3D.new()
  holder.name=id
  add_child(holder)
  rooms[id]={"root":holder,"cursor":0}
 return rooms[id]
func advance(id:String,deadline:int)->void:
 if done(id) or Time.get_ticks_usec()>=deadline:return
 var room:=reserve(id)
 var cursor:int=room.cursor
 var piece:Dictionary=parts[id][cursor]
 var path:String=piece.path
 if bad.has(path):return
 var begin:=Time.get_ticks_usec()
 var pack:PackedScene
 if DisplayServer.get_name()=="headless":
  pack=load(path) as PackedScene
 elif not pending.has(path):
  if pending.size()>=3:return
  if ResourceLoader.load_threaded_request(path,"PackedScene",false)!=OK:
   failures+=1;bad[path]=true
  else:pending[path]=true;starts+=1
 elif ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_LOADED:
  pack=ResourceLoader.load_threaded_get(path) as PackedScene
  pending.erase(path)
 elif ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_FAILED:
  pending.erase(path);bad[path]=true;failures+=1
 if pack!=null:
  var piece_node:=pack.instantiate()
  room.root.add_child(piece_node)
  room.cursor+=1;mounts+=1
  if id=="B_Time":
   for child:Node in piece_node.get_children():
    if child.has_meta("clock_slot"):
     hands[int(child.get_meta("clock_slot"))]=child
     last_minute=-1
 Budget.record_unit(&"gallery_native_part",begin)
 var elapsed:=Time.get_ticks_usec()-begin
 used_usec+=elapsed
 max_unit_usec=maxi(max_unit_usec,elapsed)
func prepare(point:Vector3,deadline:int,ids:Array)->bool:
 var complete:=true
 for id:String in ids:
  if within(id,point,false):
   staged[id]=Time.get_ticks_msec()+3000
   advance(id,available_budget(deadline))
   complete=complete and done(id)
 return complete
func publish_at(point:Vector3)->void:
 # Teleport commits run between physics and render. Expose the already-mounted destination before restoring control.
 for id:String in rooms:
  rooms[id].root.visible=within(id,point,true,4.)
 update_hands()

func update_hands()->void:
 if hands.size()!=4:return
 var now:=Time.get_time_dict_from_system()
 if now.minute==last_minute:return
 last_minute=now.minute
 for i:int in 4:
  var turn:float=(float(now.hour%12)+now.minute/60.)/12. if i%2==0 else now.minute/60.
  hands[i].basis=Basis(Vector3.UP,PI if i>=2 else 0.)*Basis(Vector3.BACK,-TAU*turn)
func _process(delta:float)->void:
 if not is_instance_valid(game) or not is_instance_valid(game.player):return
 update_hands()
 if Budget.submit(game,&"gallery",_walk_stream_step,delta):return
 _walk_stream_step(delta,Time.get_ticks_usec()+FRAME_USEC)

func _walk_stream_step(_delta:float,deadline:int)->void:
 var p:Vector3=game.player.global_position
 var look:=Vector3.ZERO
 if game.player is CharacterBody3D:look=game.player.get_real_velocity().limit_length(6.)*2.5
 var now:=Time.get_ticks_msec()
 var names:=POLICY.keys()
 for step in names.size():
  if Time.get_ticks_usec()>=deadline:break
  var id:String=names[walk_cursor]
  walk_cursor=(walk_cursor+1)%names.size()
  var wanted:bool=within(id,p,false,7.) or within(id,p+look,false,7.) or staged.get(id,0)>now
  if wanted:
   advance(id,available_budget(deadline))
  if not rooms.has(id):continue
  var room:Dictionary=rooms[id]
  var should_show:=within(id,p,true,4.)
  room.root.visible=should_show
  if not wanted and not within(id,p,true,13.):
   # Never drain a pending resource synchronously, even when its destination changes.
   var cursor:int=room.cursor
   if cursor<parts[id].size():
    var path:String=parts[id][cursor].path
    if pending.has(path):
     var status:=ResourceLoader.load_threaded_get_status(path)
     if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
     if status==ResourceLoader.THREAD_LOAD_LOADED:ResourceLoader.load_threaded_get(path)
     pending.erase(path)
   var holder:Node3D=room.root
   if holder.get_child_count():
    if id=="B_Time":hands.clear()
    var sub:Node=holder.get_child(-1)
    holder.remove_child(sub);sub.queue_free()
    room.cursor-=1
   else:
    holder.queue_free();rooms.erase(id);staged.erase(id)


func _exit_tree()->void:
 for path:String in pending:preload("res://resource_queue_v40.gd").abandon(path)
 pending.clear()
