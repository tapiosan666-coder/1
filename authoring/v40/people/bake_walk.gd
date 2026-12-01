extends SceneTree
## Refit only the walking motion. Face, proportions and all interaction clips remain authored.
const Gait = preload("res://shopper_gait_v40.gd")
const OUT := "res://assets/v40/people/"
const SAMPLES := 64

func _initialize()->void:
 run.call_deferred()

func run()->void:
 for family in ["reference","studio"]:
  for pivot in [false,true]:
   bake(family,pivot)
 quit()

func bake(family:String,pivot:bool)->void:
 var path: String = "res://assets/v20/character/FY-F-01.glb" if family=="reference" else "res://assets/v39/people/shopper-atelier.glb"
 var model:Node3D=load(path).instantiate()
 root.add_child(model)
 model.rotation.y=PI
 var rig:Skeleton3D=model.find_children("*","Skeleton3D",true,false)[0]
 var player:AnimationPlayer=model.find_children("*","AnimationPlayer",true,false)[0]
 player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 var original:=player.get_animation("Walk")
 var result:=original.duplicate() as Animation
 var bones:=[]
 var hips:=rig.find_bone("hips" if family=="reference" else "root")
 for side in 2:
  var suffix: String = "left" if side==0 else "right"
  var studio_suffix: String = ".L" if side==0 else ".R"
  var names: Array = [suffix+"UpperLeg",suffix+"LowerLeg",suffix+"Foot"] if family=="reference" else ["upperleg01"+studio_suffix,"lowerleg01"+studio_suffix,"foot"+studio_suffix]
  bones.append([rig.find_bone(names[0]),rig.find_bone(names[1]),rig.find_bone(names[2])])
 var pos_track:=new_track(result,rig,player,hips,Animation.TYPE_POSITION_3D)
 var tracks:=[]
 for leg:Array in bones:
  var per_leg:=[]
  for bone:int in leg:per_leg.append(new_track(result,rig,player,bone,Animation.TYPE_ROTATION_3D))
  tracks.append(per_leg)
 # Record the centre and height of the planted foot in the original rig.
 player.play("Walk",0.)
 var centres:=[]
 var soles:=[]
 for side in 2:
  player.seek(original.length * (.29 if side==0 else .79),true);player.advance(0.)
  var foot:Transform3D=rig.get_bone_global_pose(bones[side][2])
  centres.append(rig.to_global(foot.origin))
  soles.append(foot.basis.get_rotation_quaternion())
 for sample in range(SAMPLES+1):
  var phase:=sample/float(SAMPLES)
  var time:=phase*original.length
  player.seek(time if sample<SAMPLES else 0.,true);player.advance(0.)
  # Settle the hips only as far as both planted ankles need to be reachable.
  var drop:=0.
  var targets:=[]
  for side in 2:
   var leg_phase:=fposmod(phase+side*.5,1.)
   var arc:=Gait.pivot_ankle(leg_phase) if pivot else Gait.ankle(leg_phase)
   var foot:Vector3=centres[side]+Vector3(0.,arc.y,arc.x)
   targets.append(rig.to_local(foot))
   var hip:Vector3=rig.to_global(rig.get_bone_global_pose(bones[side][0]).origin)
   var knee:Vector3=rig.to_global(rig.get_bone_global_rest(bones[side][1]).origin)
   var span:=knee.distance_to(rig.to_global(rig.get_bone_global_rest(bones[side][0]).origin))+knee.distance_to(rig.to_global(rig.get_bone_global_rest(bones[side][2]).origin))-.004
   var planar:=Vector2(foot.x-hip.x,foot.z-hip.z).length_squared()
   drop=maxf(drop,hip.y-foot.y-sqrt(maxf(.0001,span*span-planar)))
  var pelvis:=rig.get_bone_pose_position(hips)
  pelvis+=rig.global_basis.inverse()*Vector3.DOWN*drop
  rig.set_bone_pose_position(hips,pelvis)
  result.position_track_insert_key(pos_track,time,pelvis)
  var forward:=rig.global_basis.inverse()*Vector3.FORWARD
  for side in 2:
   var leg:Array=bones[side]
   var hip:=rig.get_bone_global_pose(leg[0]).origin
   var knee:=rig.get_bone_global_pose(leg[1]).origin
   var foot:=rig.get_bone_global_pose(leg[2]).origin
   var target:Vector3=targets[side]
   var axis:=hip.direction_to(target)
   var l1:=hip.distance_to(knee);var l2:=knee.distance_to(foot)
   var dist:=clampf(hip.distance_to(target),absf(l1-l2)+.0001,l1+l2-.0001)
   var along:=(l1*l1-l2*l2+dist*dist)/(2.*dist)
   var pole:=(forward-axis*forward.dot(axis)).normalized()
   var desired_knee:=hip+axis*along+pole*sqrt(maxf(0.,l1*l1-along*along))
   point_bone(rig,leg[0],leg[1],desired_knee)
   point_bone(rig,leg[1],leg[2],target)
   set_rotation(rig,leg[2],soles[side])
   for i in 3:
    result.rotation_track_insert_key(tracks[side][i],time,rig.get_bone_pose_rotation(leg[i]))
 result.loop_mode=Animation.LOOP_LINEAR
 var ok:=ResourceSaver.save(result,OUT+family+("-pivot.res" if pivot else "-walk.res"),ResourceSaver.FLAG_COMPRESS)
 if ok!=OK:push_error("save walk: "+error_string(ok));quit(1);return
 model.free()

func new_track(a:Animation,rig:Skeleton3D,p:AnimationPlayer,bone:int,type:Animation.TrackType)->int:
 var path:=NodePath(str(p.get_node(p.root_node).get_path_to(rig))+":"+str(rig.get_bone_name(bone)))
 var index:=a.find_track(path,type)
 if index<0:
  index=a.add_track(type)
  a.track_set_path(index,path)
 else:
  for key in range(a.track_get_key_count(index)-1,-1,-1):a.track_remove_key(index,key)
 return index

func point_bone(rig:Skeleton3D,bone:int,tip:int,target:Vector3)->void:
 var old:=rig.get_bone_global_pose(bone)
 var delta:=Quaternion(old.origin.direction_to(rig.get_bone_global_pose(tip).origin),old.origin.direction_to(target))
 set_rotation(rig,bone,delta*old.basis.get_rotation_quaternion())

func set_rotation(rig:Skeleton3D,bone:int,rot:Quaternion)->void:
 var parent:=rig.get_bone_parent(bone)
 var relative:=rig.get_bone_global_pose(parent).basis.get_rotation_quaternion().inverse()*rot
 rig.set_bone_pose_rotation(bone,relative.normalized())
