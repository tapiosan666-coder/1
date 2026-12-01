extends SkeletonModifier3D
## Add head and shoulder reactions in skeleton space, after the authored animation has sampled.
var performance:String=""
var clock:=0.
var look_yaw:=0.
var phase:=0.
var bones:Dictionary={}
func _ready()->void:
 var sk:=get_skeleton()
 if sk==null:return
 for name in ["head","neck01","upperarm01.R","lowerarm01.R","upperarm01.L","lowerarm01.L"]:
  bones[name]=sk.find_bone(name)
func rotate_in_skeleton(sk:Skeleton3D,bone:String,axis:Vector3,rad:float)->void:
 var i:int=bones.get(bone,-1)
 if i<0 or absf(rad)<.0001:return
 var parent_id:=sk.get_bone_parent(i)
 var frame:=sk.get_bone_global_pose(parent_id).basis.orthonormalized() if parent_id>=0 else Basis.IDENTITY
 var local_axis:Vector3=frame.inverse()*axis
 sk.set_bone_pose_rotation(i,Quaternion(local_axis.normalized(),rad)*sk.get_bone_pose_rotation(i))
func _process_modification()->void:
 var sk:=get_skeleton()
 if sk==null:return
 var t:=clock+phase
 var beat:float=smoothstep(-.38,.75,sin(t*1.07))
 var low:float=.03*sin(t*.69)
 rotate_in_skeleton(sk,"head",Vector3.UP,look_yaw-.04*sin(t*.41))
 match performance:
  "conversation":
   rotate_in_skeleton(sk,"head",Vector3.RIGHT,.075*sin(t*2.6)*beat)
   rotate_in_skeleton(sk,"upperarm01.R",Vector3.RIGHT,-.12*beat)
   rotate_in_skeleton(sk,"lowerarm01.R",Vector3.RIGHT,-.29*beat)
  "information","event":
   rotate_in_skeleton(sk,"neck01",Vector3.RIGHT,.08 if performance=="information" else -.045)
   rotate_in_skeleton(sk,"head",Vector3.UP,.13*sin(t*.52))
  "waiting","seated","seated_static":
   rotate_in_skeleton(sk,"neck01",Vector3.RIGHT,low)
