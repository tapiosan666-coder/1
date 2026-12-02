extends SkeletonModifier3D
## Additive upper-body acting on the studio and reference rigs after their authored clip.
## Hips and legs stay on their distance-sampled gait and foot-placement tracks.
var acting
var performance: String=""
var clock:=0.
var phase:=0.
var stride:=0.
var walking:=0.
var bones: Dictionary={}
func _ready()->void:
 var sk:=get_skeleton()
 if sk==null:return
 for names in [["head","head"],["neck","neck01"],["upperChest","spine01"],["chest","spine02"],["rightUpperArm","upperarm01.R"],["rightLowerArm","lowerarm01.R"],["leftUpperArm","upperarm01.L"]]:
  var id:=sk.find_bone(names[0])
  if id<0:id=sk.find_bone(names[1])
  bones[names[0]]=id
func rotate_in_skeleton(sk:Skeleton3D,bone:String,axis:Vector3,rad:float)->void:
 var i:int=bones.get(bone,-1)
 if i<0 or absf(rad)<.0003:return
 var parent_id:=sk.get_bone_parent(i)
 var frame:=sk.get_bone_global_pose(parent_id).basis.orthonormalized() if parent_id>=0 else Basis.IDENTITY
 var local_axis:Vector3=frame.inverse()*axis
 sk.set_bone_pose_rotation(i,Quaternion(local_axis.normalized(),rad)*sk.get_bone_pose_rotation(i))
func _process_modification()->void:
 var sk:=get_skeleton()
 if sk==null or acting==null:return
 var gait:=cos(TAU*stride)*walking
 var breathing:=sin(clock*1.32+phase)*.009*(1.-walking)
 rotate_in_skeleton(sk,"chest",Vector3.UP,.04*gait+acting.yaw*.14)
 rotate_in_skeleton(sk,"upperChest",Vector3.FORWARD,.022*gait+.028*acting.reach)
 rotate_in_skeleton(sk,"upperChest",Vector3.RIGHT,breathing+.065*acting.reach)
 rotate_in_skeleton(sk,"neck",Vector3.UP,acting.yaw*.26-.04*gait)
 rotate_in_skeleton(sk,"head",Vector3.UP,acting.yaw*.60)
 rotate_in_skeleton(sk,"head",Vector3.RIGHT,acting.pitch-breathing)
 rotate_in_skeleton(sk,"rightUpperArm",Vector3.RIGHT,-.22*acting.reach-.12*acting.palm)
 rotate_in_skeleton(sk,"rightLowerArm",Vector3.RIGHT,-.22*acting.reach-.35*acting.palm)
 rotate_in_skeleton(sk,"leftUpperArm",Vector3.FORWARD,.06*acting.palm)
