extends Node3D
## The parent owns movement, ID and physics. This object only performs the motion.
const STYLES := ["linen", "denim", "terrace"]
const STRIDE := {"linen":1.20, "denim":1.28, "terrace":1.17}
var model:Node3D
var rig:Skeleton3D
var animation:AnimationPlayer
var style:String
var cycle_metres:float
var current_clip: StringName
var face_parts:Array[MeshInstance3D]=[]
var ankles:Array[int]=[]
var toes:Array[int]=[]
var phase_offset:=0.
var reference_variant:="cast"
var expression:="normal"
var expression_data:Dictionary
var face_clock:=0.
var face_weights:Dictionary={}
var seated_hip:=Vector3.ZERO
var seat_height:float=.47
var seat_back:float=.28
var last_feet:Vector3
var have_feet:=false
var stride_phase:=0.
var last_heading:=0.
var step_rate:=0.
var last_state_time:=0.
static func use_original()->bool:
	return OS.get_cmdline_user_args().has("--original-people") or OS.get_cmdline_user_args().has("--v19-reference")
static func wardrobe(id:String,reference:bool=false)->String:
	return "linen" if reference or id=="V18-A-01" else STYLES[absi(id.hash())%STYLES.size()]
static func scene_path(cut:String)->String:
	return "res://assets/characters/"+cut+".glb"

func fit(scene:PackedScene,cut:String,seed_value:int)->void:
	style=cut
	cycle_metres=STRIDE[style]
	phase_offset=float(absi(seed_value)%4093)/4093.
	model=scene.instantiate()
	model.rotation.y=PI
	add_child(model)
	rig=model.find_children("*","Skeleton3D",true,false)[0]
	animation=model.find_children("*","AnimationPlayer",true,false)[0]
	animation.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for key in ["Walk","WalkFormal","Idle","Seated","Talk","Browse"]:
		animation.get_animation(key).loop_mode=Animation.LOOP_LINEAR
	for piece:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if piece.mesh==null:continue
		if piece.mesh.get_blend_shape_count()>0:face_parts.append(piece)
		for surface in piece.mesh.get_surface_count():
			var original:=piece.mesh.surface_get_material(surface) as StandardMaterial3D
			if original==null or original.resource_name not in ["Brows","Lashes","Iris"]:continue
			piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var key:=cut+str(original.resource_name)
			if not face_materials.has(key):
				var mat:=ShaderMaterial.new()
				if original.resource_name=="Iris":
					mat.shader=preload("res://assets/characters/eye.gdshader")
					mat.set_shader_parameter("eye_map",original.albedo_texture)
				else:
					mat.shader=preload("res://assets/characters/facial_cards.gdshader")
					mat.set_shader_parameter("fiber",original.albedo_texture)
					mat.set_shader_parameter("opacity",.75 if original.resource_name=="Brows" else .64)
					mat.render_priority=2
				face_materials[key]=mat
			piece.set_surface_override_material(surface,face_materials[key])
	for side in ["l","r"]:
		ankles.append(rig.find_bone("foot_"+side))
		toes.append(rig.find_bone("ball_"+side))
	expression_data=JSON.parse_string(FileAccess.get_file_as_string("res://source/v20/expressions.json"))
	# Measure the pelvis in *model* space before the actor is attached to the tree.
	animation.play("Seated",0.)
	animation.advance(0.)
	var basis_xform:=model.transform
	var node:Node3D=rig
	var rig_xform:=Transform3D.IDENTITY
	while node!=model:
		rig_xform=node.transform*rig_xform
		node=node.get_parent()
	seated_hip=basis_xform*rig_xform*rig.get_bone_global_pose(rig.find_bone("pelvis")).origin
	animation.play("Idle",0.)
	animation.advance(0.)

func set_expression(value:String,immediate:=false)->void:
	if expression_data.has(value):expression=value
	if immediate:apply_face(1.)

func apply_face(dt:float)->void:
	face_clock+=dt
	var age:=fposmod(face_clock+phase_offset*3.2,3.65+phase_offset)
	var blink:=sin(PI*age/.18) if age<.18 else 0.
	var weights:={"Blink":blink,"Smile":.84 if expression=="happy" else .47 if expression=="smile" else .11 if current_clip=="Talk" else 0.,"Concern":.75 if expression=="worried" else 0.,"Frown":.76 if expression=="sullen" else 0.,"Wonder":.84 if expression=="surprised" else 0.}
	for key:String in weights:
		var value:float=weights[key] if key=="Blink" else move_toward(float(face_weights.get(key,0.)),weights[key],dt*4.)
		if face_weights.has(key) and is_equal_approx(face_weights[key],value):continue
		face_weights[key]=value
		for piece:MeshInstance3D in face_parts:
			var index:=piece.find_blend_shape_by_name(key)
			if index>=0:piece.set_blend_shape_value(index,value)

func sample(request:String,seconds:float,phase:float,dt:float,seat_weight:float=0.)->void:
	var clip:=request
	match request:
		"Pivot":clip="WalkFormal"
		"SitIdle":clip="Seated"
		"Stop","waiting":clip="Idle"
	if not animation.has_animation(clip):clip="Idle"
	var changed:=current_clip!=StringName(clip)
	if changed:
		animation.play(clip,.16 if current_clip!=&"" else 0.)
		current_clip=clip
	var duration:=animation.get_animation(clip).length
	var time:=seconds
	if request in ["Walk","WalkFormal","Pivot"]:
		time=fposmod(phase,1.)*duration
	elif clip in ["SitDown","StandUp"]:
		time=clampf(seconds/1.35,0.,1.)*duration
	else:
		time=fposmod(seconds+phase_offset*duration,duration)
	# Advance the blend clock and sample the source by actual distance, including
	# after a collision or a frame-rate change. No integrated root displacement.
	animation.advance(dt)
	animation.seek(time,true)
	if not look_key.is_empty():
		var head:=rig.find_bone("head")
		rig.set_bone_pose_scale(head,Vector3(identity_width,1.,1.))
	if request in ["Idle","Talk","Walk","WalkFormal","Browse"] and is_inside_tree():
		var head_index:=rig.find_bone("head")
		var head_pose:=rig.get_bone_global_pose(head_index)
		var local_axes:=rig.global_basis.orthonormalized().inverse()*global_basis.orthonormalized()
		var lift:=.068 if request in ["Talk","Idle"] else .034
		var glance:=.045*sin(seconds*.91+phase_offset*TAU) if request in ["Talk","Browse"] else 0.
		head_pose.basis=Basis(local_axes.y,glance)*Basis(local_axes.x,lift)*head_pose.basis
		rig.set_bone_global_pose(head_index,head_pose)
	model.position=Vector3(0.,(seat_height+.085-seated_hip.y)*seat_weight,(seat_back-seated_hip.z)*seat_weight)
	apply_face(dt)
	update_bag()

func perform_at(feet:Vector3,yaw:float,clip:String,seconds:float,dt:float,sitting:bool=false)->void:
	if have_feet:
		var delta:=feet-last_feet
		var distance:=Vector2(delta.x,delta.z).length()
		if distance<1. and dt>0.:
			stride_phase=fposmod(stride_phase+distance/(cycle_metres*scale.y),1.)
			step_rate=move_toward(step_rate,distance/dt,dt*4.)
			if clip=="Walk" and distance<.001 and step_rate<.06:clip="Idle"
			if clip=="Idle" and absf(angle_difference(last_heading,yaw))>dt*.25:
				clip="Pivot"
				stride_phase=fposmod(stride_phase+absf(angle_difference(last_heading,yaw))/PI,1.)
	else:stride_phase=phase_offset
	have_feet=true;last_feet=feet;last_heading=yaw
	position=feet
	rotation.y=yaw
	sample(clip,seconds,stride_phase,dt,1. if sitting else 0.)

func state()->Dictionary:
	return {"expression":expression,"actual_player_clip":str(current_clip),"player_time_seconds":animation.current_animation_position,"variant":reference_variant}

# Appearance choices belong to the identity game; select shared overrides by
# option tuple so promoting a clone never changes its clues or save record.
static var look_materials:Dictionary={}
var look_key:=""
static var face_materials:Dictionary={}
func match_identity(options:Dictionary,id:int)->void:
	var skin:=clampi(int(options.get("skin",0)),0,2)
	var hair:=clampi(int(options.get("hair",0)),0,2)
	var width:=clampi(int(options.get("width",1)),0,2)
	var key:="%d/%d/%d/%d" % [skin,hair,width,id%12]
	if key==look_key:return
	look_key=key
	carry("satchel" if id%6==1 else "carrier" if id%6==3 else "")
	var clothes=[Color("ffffff"),Color("e6cab8"),Color("a5c7c2"),Color("b8b4dc"),Color("e5c599"),Color("a0bac8"),Color("e2dbbd"),Color("d5a9b2"),Color("9fb6d5"),Color("d7c29b"),Color("bed3ae"),Color("ccb3d5")]
	var colors={"Skin":[Color.WHITE,Color("cea382"),Color("ffddd2")][skin],"Hair":[Color("ada7a5"),Color("cdaf9a"),Color("ffe3bc")][hair],"Tailoring":clothes[id%12]}
	for piece:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		for surface in piece.mesh.get_surface_count():
			var original:=piece.mesh.surface_get_material(surface) as StandardMaterial3D
			if original==null or not colors.has(str(original.resource_name)):continue
			var tint:Color=colors[str(original.resource_name)]
			var mk:="%s/%s/%s"%[style,original.resource_name,tint.to_html()]
			if not look_materials.has(mk):
				var m=original.duplicate()
				m.albedo_color=tint
				look_materials[mk]=m
			piece.set_surface_override_material(surface,look_materials[mk])
	identity_width=[.93,1.,1.08][width]

var identity_width:=1.

# Keep the authored swing arc. Offset each ankle by the *difference* between
# its tread and the actor origin, solving the knee in the source bend plane.
func tread_height(point:Vector3,flights:Array)->float:
	for n in range(0,flights.size(),2):
		var start:=Vector3(flights[n][0],flights[n][1],flights[n][2])
		var end:=Vector3(flights[n+1][0],flights[n+1][1],flights[n+1][2])
		var run:=Vector2(end.x-start.x,end.z-start.z)
		var offset:=Vector2(point.x-start.x,point.z-start.z)
		var fraction:=offset.dot(run)/run.length_squared()
		if fraction<0. or fraction>=1. or absf(offset.cross(run.normalized()))>1.:continue
		var plane:=lerpf(start.y,end.y,fraction)
		if absf(point.y-plane)>.035:continue
		# Authored public shop-floor flights have sixteen horizontal slabs.
		return lerpf(start.y,end.y,floorf(fraction*16.)/16.)
	return point.y

func follow_steps(body:CharacterBody3D,base_y:float)->void:
	if not rig.is_inside_tree():return
	var space:=body.get_world_3d().direct_space_state
	for side in ankles.size():
		var ankle:int=ankles[side]
		var knee:=rig.get_bone_parent(ankle)
		var hip:=rig.get_bone_parent(knee)
		var end:=rig.get_bone_global_pose(ankle)
		var sole:=rig.to_global(rig.get_bone_global_pose(toes[side]).origin)
		var ray:=PhysicsRayQueryParameters3D.create(Vector3(sole.x,base_y+.48,sole.z),Vector3(sole.x,base_y-.44,sole.z),1,[body.get_rid()])
		var hit:=space.intersect_ray(ray)
		if hit.is_empty() or Vector3(hit.normal).y<.65:continue
		var surface:=tread_height(hit.position,body.get("record").get("step_flights",[]))
		var rise:=clampf(surface-base_y,-.39,.24)
		if absf(rise)<.006:continue
		var target:=rig.to_local(rig.to_global(end.origin)+Vector3.UP*rise)
		var thigh:=rig.get_bone_global_pose(hip)
		var shin:=rig.get_bone_global_pose(knee)
		var a:=thigh.origin
		var b:=shin.origin
		var c:=end.origin
		var l1:=a.distance_to(b)
		var l2:=b.distance_to(c)
		var axis:=a.direction_to(target)
		var length:=clampf(a.distance_to(target),absf(l1-l2)+.0001,l1+l2-.0001)
		var along:=(l1*l1-l2*l2+length*length)/(2.*length)
		var pole:=(b-a)-axis*(b-a).dot(axis)
		if pole.length_squared()<.00001:pole=rig.global_basis.inverse()*(-body.global_basis.z)
		var middle:=a+axis*along+pole.normalized()*sqrt(maxf(0.,l1*l1-along*along))
		thigh.basis=Basis(Quaternion((b-a).normalized(),(middle-a).normalized()))*thigh.basis
		rig.set_bone_global_pose(hip,thigh)
		shin=rig.get_bone_global_pose(knee)
		var foot:=rig.get_bone_global_pose(ankle)
		shin.basis=Basis(Quaternion((foot.origin-shin.origin).normalized(),shin.origin.direction_to(target)))*shin.basis
		rig.set_bone_global_pose(knee,shin)
		foot=rig.get_bone_global_pose(ankle)
		foot.basis=end.basis
		rig.set_bone_global_pose(ankle,foot)

var carried:MeshInstance3D
var bag_kind:=""
static var bag_material:StandardMaterial3D
func carry(kind:String)->void:
	if kind==bag_kind:return
	bag_kind=kind
	if carried==null:
		carried=MeshInstance3D.new()
		add_child(carried)
	carried.visible=not kind.is_empty()
	if kind.is_empty():return
	carried.mesh=load("res://assets/gameplay/"+kind+".res")
	if bag_material==null:
		bag_material=StandardMaterial3D.new()
		bag_material.vertex_color_use_as_albedo=true
		bag_material.roughness=.79
	carried.material_override=bag_material
func update_bag()->void:
	if carried==null or not carried.visible or not is_inside_tree():return
	if bag_kind=="carrier":
		var palm:=to_local(rig.to_global(rig.get_bone_global_pose(rig.find_bone("hand_r")).origin))
		carried.position=palm-Vector3(.207,.825,-.004)+Vector3(.025,-.055,0.)
	else:
		var hips:=to_local(rig.to_global(rig.get_bone_global_pose(rig.find_bone("pelvis")).origin))
		carried.position=hips-Vector3(0,.97,0)
