extends Node3D
## The companion walks on the same solid floors as the player. Only a new landing or fast travel recalls it.
var game
var hunt
var model:Node3D
var limbs:Array[Node3D]=[]
var head:Node3D
var tail:Node3D
var slot:=0
var directed:=-1
var target:=-1
var progress:=0.0
var retry:=0.0
var elapsed:=0.0
var route:=PackedVector3Array()
var skipped:Dictionary={}
var last_plan:=Vector3.INF
var suspended:=true
var phrase:Label3D
var capsule:=CapsuleShape3D.new()

func setup(owner_game, identity) -> void:
 game=owner_game
 hunt=identity
 capsule.height=.34
 capsule.radius=.135
 hide()

func build_visual()->void:
 model=load("res://assets/v39field/search_cat.glb").instantiate()
 add_child(model)
 for key in ["ForeLeft","HindRight","ForeRight","HindLeft"]:
  limbs.append(model.find_child(key,true,false) as Node3D)
 head=model.find_child("Head",true,false)
 tail=model.find_child("Tail",true,false)
 phrase=Label3D.new()
 phrase.font=game.font
 phrase.position.y=.77
 phrase.pixel_size=.0018
 phrase.font_size=32
 phrase.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 phrase.outline_size=6
 add_child(phrase)
 hide()

func reset() -> void:
 target=-1
 directed=-1
 progress=0.
 route.clear()
 skipped.clear()
 suspended=true
 hide()

func floor_point(p:Vector3) -> Vector3:
 var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.44,p-Vector3.UP*.49,1,[game.player.get_rid()])
 var hit:=get_world_3d().direct_space_state.intersect_ray(q)
 if hit.is_empty() or Vector3(hit.normal).y<.74:return Vector3.INF
 return Vector3(hit.position)+Vector3.UP*.014

func edge(a:Vector3,b:Vector3) -> bool:
 var flat:=Vector3(b.x-a.x,0,b.z-a.z)
 if absf(a.y-b.y)>.32:return false
 var space:=get_world_3d().direct_space_state
 var q:=PhysicsShapeQueryParameters3D.new()
 q.shape=capsule
 q.collision_mask=1
 q.exclude=[game.player.get_rid()]
 q.transform.origin=a+Vector3.UP*.21
 q.motion=b-a
 if space.cast_motion(q)[0]<.996:return false
 for i in range(1,ceili(flat.length()/.57)+1):
  var p:=a.lerp(b,minf(1.,i*.57/maxf(flat.length(),.001)))
  if floor_point(p)==Vector3.INF:return false
 return true

func direct(id:int)->void:
 directed=id
 skipped.erase(id);target=-1;route.clear();progress=0.;retry=0.

func recall() -> bool:
 var base:Vector3=game.player.global_position
 for off:Vector3 in [Vector3(.63,0,.35).rotated(Vector3.UP,slot*2.1),Vector3(-.63,0,.35),Vector3(0,0,.7),Vector3.ZERO]:
  var at:=floor_point(base+game.player.global_basis*off)
  if at==Vector3.INF:continue
  var query:=PhysicsShapeQueryParameters3D.new()
  query.shape=capsule; query.transform.origin=at+Vector3.UP*.22;query.collision_mask=1;query.exclude=[game.player.get_rid()]
  if not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():continue
  global_position=at
  reset_physics_interpolation()
  suspended=false
  show()
  return true
 return false

func approach(start:Vector3,end:Vector3,tolerance:float,eye:float) -> PackedVector3Array:
 # Small local A* around displays. The same capsule and support checks are used during traversal.
 # An unobstructed approach avoids running a grid search down a straight aisle.
 var delta:=end-start;delta.y=0
 if delta.length()>tolerance:
  var near:=floor_point(end-delta.normalized()*tolerance*.80)
  if near!=Vector3.INF and edge(start,near) and hunt.clear_sight(near+Vector3.UP*.48,end+Vector3.UP*eye):
   return PackedVector3Array([near])
 var search_radius:=ceili((13.+3.*int(hunt.run.upgrades.get("cat_range",0)))/.83)
 var opens:Array[Vector2i]=[Vector2i.ZERO]
 var costs:Dictionary={Vector2i.ZERO:0.}
 var parent:Dictionary={}
 var coords:Dictionary={Vector2i.ZERO:start}
 var seen:Dictionary={}
 var directions:=[Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN,Vector2i(1,1),Vector2i(-1,1),Vector2i(-1,-1),Vector2i(1,-1)]
 var test_count:=0
 while not opens.is_empty() and test_count<100:
  var best:=0
  var score:=INF
  for i in opens.size():
   var key:Vector2i=opens[i]
   var f:float=costs[key]+Vector3(coords[key]).distance_to(end)
   if f<score:
    best=i
    score=f
  var current:Vector2i=opens.pop_at(best)
  if seen.has(current):continue
  seen[current]=true
  test_count+=1
  var p:Vector3=coords[current]
  if p.distance_to(end)<=tolerance and hunt.clear_sight(p+Vector3.UP*.48,end+Vector3.UP*eye):
   var answer:=PackedVector3Array()
   while parent.has(current):
    answer.append(coords[current])
    current=parent[current]
   answer.reverse()
   return answer
  for dir:Vector2i in directions:
   var next:=current+dir
   if seen.has(next) or next.length_squared()>search_radius*search_radius:continue
   var travel:float=costs[current]+Vector2(dir).length()*.83
   if travel>=float(costs.get(next,INF)):continue
   if not coords.has(next):coords[next]=floor_point(start+Vector3(next.x*.83,0,next.y*.83))
   var to:Vector3=coords[next]
   if to==Vector3.INF or not edge(p,to):continue
   parent[next]=current
   costs[next]=travel
   opens.append(next)
 return PackedVector3Array()

func _physics_process(dt:float) -> void:
 if not hunt.active or hunt.run==null or hunt.run.won or int(hunt.run.upgrades.cat)==0 or int(hunt.run.upgrades.get("cat_extra",0))<slot:
  if not suspended:reset()
  return
 if not hunt.active_play():return
 if model==null:build_visual()
 var player_pos:Vector3=game.player.global_position
 if not game.player.belt_id.is_empty() or not game.player.is_on_floor():
  return
 if suspended or global_position.distance_to(player_pos)>24.0 or absf(global_position.y-player_pos.y)>1.0:
  target=-1; progress=0.;route.clear()
  if not recall():return
 elapsed+=dt
 retry-=dt
 if target>=0 and (hunt.run.eliminated[target] or (hunt.run.located and target==hunt.run.true_id)):
  target=-1;progress=0.;route.clear()
 if retry<=0. and target<0:
  retry=1.3
  var ids:Array=hunt.nearby(global_position,11.0+3.0*int(hunt.run.upgrades.get("cat_range",0)))
  ids.sort_custom(func(a,b):return global_position.distance_squared_to(hunt.person_position(a))<global_position.distance_squared_to(hunt.person_position(b)))
  if directed>=0 and directed in ids:
   ids.erase(directed);ids.push_front(directed)
  var attempts:=0
  for id:int in ids:
   if hunt.run.eliminated[id] or (hunt.run.located and id==hunt.run.true_id) or float(skipped.get(id,0))>elapsed:continue
   if is_instance_valid(game.field_kit) and game.field_kit.cats.any(func(other):return other!=self and other.target==id):continue
   var p:Vector3=hunt.person_position(id)
   if absf(p.y-global_position.y)>.55:continue
   var close:=global_position.distance_to(p)<=2.15 and bool(hunt.clear_sight(global_position+Vector3.UP*.48,p+Vector3.UP))
   var trial:=PackedVector3Array() if close else approach(global_position,p,1.94,1.)
   if close or not trial.is_empty():
    target=id;last_plan=p;route=trial;directed=-1
    break
   skipped[id]=elapsed+8.
   attempts+=1
   if attempts>=2:break
 var examining:=false
 if target>=0:
  var p:Vector3=hunt.person_position(target)
  examining=absf(p.y-global_position.y)<.55 and global_position.distance_to(p)<2.2 and bool(hunt.clear_sight(global_position+Vector3.UP*.48,p+Vector3.UP))
  if examining:
   route.clear()
   face(p,dt)
   var needed:float=[20.,12.,6.][int(hunt.run.upgrades.cat_speed)]
   progress+=dt
   phrase.text=["ミケ","ハル","スズ"][slot]+"   %d%%" % mini(100,roundi(100.*progress/needed))
   if progress>=needed:
    hunt.resolve(target,2)
    target=-1; progress=0.;retry=.3
  else:
   progress=0.
   if retry<=0. and (route.is_empty() or last_plan.distance_to(p)>1.3):
    route=approach(global_position,p,1.94,1.);last_plan=p;retry=.9
    if route.is_empty():skipped[target]=elapsed+6.;target=-1
 if not examining and target<0 and retry<1.28 and retry>1.2 and global_position.distance_to(player_pos)>2.8:
  route=approach(global_position,player_pos,1.7,1.)
 if not examining:phrase.text=""
 var moving:=false
 if not examining and not route.is_empty():
  var to:=route[0]
  if global_position.distance_to(to)<.045:route.remove_at(0)
  else:
   var next:=global_position.move_toward(to,dt*(2.05+.55*int(hunt.run.upgrades.get("cat_search",0))))
   if not edge(global_position,next):route.clear()
   else:
    face(to,dt);global_position=next;moving=true
 var swing:=sin(elapsed*11.)*.28 if moving else 0.
 for i in limbs.size():
  if limbs[i]!=null:limbs[i].rotation.x=lerp_angle(limbs[i].rotation.x, swing if i<2 else -swing, minf(1.,dt*12.))
 if head!=null:head.rotation.x=sin(elapsed*4.)*.12 if examining else sin(elapsed*1.7)*.025
 if tail!=null:tail.rotation.z=sin(elapsed*2.3)*.21

func face(at:Vector3,dt:float) -> void:
 var d:=at-global_position
 if Vector2(d.x,d.z).length_squared()>.0004:rotation.y=lerp_angle(rotation.y,atan2(-d.x,-d.z),minf(1.,dt*8.))
