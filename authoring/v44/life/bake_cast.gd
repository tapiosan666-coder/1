extends SceneTree
const OUT:="res://assets/v44/life/"
const SHADER:=preload("res://assets/v44/life/portrait.gdshader")
var stage:String
var rig:Skeleton3D
func _initialize()->void:run.call_deferred()
func unpack(src:Image,b:int,row:int)->Transform3D:
	var x:=src.get_pixel(b*3,row);var y:=src.get_pixel(b*3+1,row);var z:=src.get_pixel(b*3+2,row)
	return Transform3D(Basis(Vector3(x.r,y.r,z.r),Vector3(x.g,y.g,z.g),Vector3(x.b,y.b,z.b)),Vector3(x.a,y.a,z.a))
func write_matrix(img:Image,b:int,row:int,xf:Transform3D)->void:
	for j in 3:img.set_pixel(b*3+j,row,Color(xf.basis.x[j],xf.basis.y[j],xf.basis.z[j],xf.origin[j]))
func aimed(x:Transform3D,axis:Vector3,wanted:Vector3,amount:float)->Transform3D:
	if axis.length_squared()<.00001 or wanted.length_squared()<.00001:return x
	var delta:=Quaternion.IDENTITY.slerp(Quaternion(axis.normalized(),wanted.normalized()),amount)
	return Transform3D(Basis(delta)*x.basis,x.origin)
func descends(bone:int,ancestor:int)->bool:
	while bone>=0:
		if bone==ancestor:return true
		bone=rig.get_bone_parent(bone)
	return false
func reach(poses:Array[Transform3D],side:String,target:Vector3,elbow_offset:Vector3,amount:float)->void:
	var shoulder:=rig.find_bone(side+"UpperArm");var elbow:=rig.find_bone(side+"LowerArm");var wrist:=rig.find_bone(side+"Hand")
	var a:=poses[shoulder].origin;var b:=poses[elbow].origin;var c:=poses[wrist].origin
	var l1:=a.distance_to(b);var l2:=b.distance_to(c);var line:=(target-a).normalized()
	var d:=clampf(a.distance_to(target),absf(l1-l2)+.002,l1+l2-.002)
	var along:=(l1*l1-l2*l2+d*d)/(2.*d)
	var bend:=(elbow_offset-line*elbow_offset.dot(line)).normalized()
	var goal:=a+line*along+bend*sqrt(maxf(0.,l1*l1-along*along))
	var up:=aimed(poses[shoulder],b-a,goal-a,amount)
	var first:=up*poses[shoulder].affine_inverse()
	var low:=first*poses[elbow];var end:=first*poses[wrist]
	low=aimed(low,end.origin-low.origin,a+line*d-low.origin,amount)
	var next:=low*poses[elbow].affine_inverse()
	for i in poses.size():
		if i==shoulder:poses[i]=up
		elif i==elbow or descends(i,elbow):poses[i]=next*poses[i]
		elif descends(i,shoulder):poses[i]=first*poses[i]
func turn_group(poses:Array[Transform3D],bone:String,axis:Vector3,angle:float)->void:
	var b:=rig.find_bone(bone);var pivot:=poses[b].origin;var turn:=Basis(axis,angle)
	var delta:=Transform3D(turn,pivot-turn*pivot)
	for i in poses.size():
		if i==b or descends(i,b):poses[i]=delta*poses[i]
func make_poses()->ImageTexture:
	var src:Image=load("res://assets/v40/people/reference-pose.res")
	var img:=Image.create(src.get_width(),13*12,false,Image.FORMAT_RGBAH)
	img.blit_rect(src,Rect2i(Vector2i.ZERO,src.get_size()),Vector2i.ZERO)
	for clip in range(8,13):
		for frame in 12:
			var t:=float(frame)/12.;var beat:=.5-.5*cos(t*TAU);var breathe:=sin(t*TAU)
			var row:=(3 if clip==12 else 0)*12+frame
			var poses:Array[Transform3D]=[]
			for b in rig.get_bone_count():poses.append(unpack(src,b,row)*rig.get_bone_global_rest(b))
			var hip:=poses[0].origin
			var left:=hip+Vector3(.14,.14,-.02);var right:=hip+Vector3(-.15,.12,.09)
			match clip:
				8:
					right=hip+Vector3(-.19+.12*beat,.12+.24*beat,.26+.09*beat)
					left=hip+Vector3(.13,.17+.04*beat,.25)
				9:
					right=hip+Vector3(-.17+.10*beat,.14+.09*beat,.20+.18*beat)
					left=hip+Vector3(.19,.12+.06*beat,.24)
				10:
					right=hip+Vector3(-.15-.12*beat,.15+.17*beat,.11+.19*beat)
				11:
					left=hip+Vector3(.19,.20+.045*beat,.17+.10*beat)
					right=hip+Vector3(-.09,.20-.06*beat,.22)
				12:
					# A diner raises their fork to the mouth in front of the
					# seated (not standing) chest, then returns it to the table.
					var head:=poses[rig.find_bone("head")].origin
					right=(hip+Vector3(-.15,.15,.30)).lerp(head+Vector3(-.055,.025,.092),beat)
					left=hip+Vector3(.14,.13,.23)
			reach(poses,"right",right,Vector3(-1.,-.7,-.18),1.)
			reach(poses,"left",left,Vector3(1.,-.7,-.18),1.)
			turn_group(poses,"neck",Vector3.UP,breathe*.095)
			turn_group(poses,"head",Vector3.RIGHT,(-.052 if clip in [9,11] else .027)+breathe*.022)
			for side:String in ["right","left"]:
				for finger:String in ["Index","Middle","Ring","Little"]:
					turn_group(poses,side+finger+"Proximal",Vector3.FORWARD,(.13+beat*.21)*(-1. if side=="right" else 1.))
			for b in rig.get_bone_count():write_matrix(img,b,clip*12+frame,poses[b]*rig.get_bone_global_rest(b).affine_inverse())
	var tex:=ImageTexture.create_from_image(img);ResourceSaver.save(tex,OUT+"gestures.res",ResourceSaver.FLAG_COMPRESS)
	return load(OUT+"gestures.res")
func mesh_file(model:String,lod:String,material:ShaderMaterial,remap:Array[int])->void:
	var path:=stage+"/"+model+"-"+lod
	var rows:=FileAccess.get_file_as_bytes(path+".vb").to_float32_array()
	var ix:=FileAccess.get_file_as_bytes(path+".ib").to_int32_array()
	var vs:=PackedVector3Array();var ns:=PackedVector3Array();var bone:=PackedVector2Array();var weight:=PackedVector2Array()
	var atlas:=PackedFloat32Array();var blink:=PackedFloat32Array();var mouth:=PackedFloat32Array()
	for i in range(0,rows.size(),18):
		vs.append(Vector3(rows[i],rows[i+1],rows[i+2]));ns.append(Vector3(rows[i+3],rows[i+4],rows[i+5]))
		bone.append(Vector2(remap[int(rows[i+6])],remap[int(rows[i+7])]))
		weight.append(Vector2(rows[i+8],rows[i+9]))
		atlas.append(rows[i+10]);atlas.append(rows[i+11])
		for j in range(12,15):blink.append(rows[i+j])
		for j in range(15,18):mouth.append(rows[i+j])
	var ar:Array=[];ar.resize(Mesh.ARRAY_MAX);ar[Mesh.ARRAY_VERTEX]=vs;ar[Mesh.ARRAY_NORMAL]=ns
	ar[Mesh.ARRAY_TEX_UV]=bone;ar[Mesh.ARRAY_TEX_UV2]=weight;ar[Mesh.ARRAY_INDEX]=ix
	ar[Mesh.ARRAY_CUSTOM0]=atlas;ar[Mesh.ARRAY_CUSTOM1]=blink;ar[Mesh.ARRAY_CUSTOM2]=mouth
	var flags:=(Mesh.ARRAY_CUSTOM_RG_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)|(Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)|(Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)
	var out:=ArrayMesh.new();out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar,[],{},flags)
	out.surface_set_material(0,material)
	var filename:=OUT+model+("" if lod=="near" else "-"+lod)+".res"
	if ResourceSaver.save(out,filename,ResourceSaver.FLAG_COMPRESS)!=OK:push_error(filename)
func run()->void:
	stage=OS.get_cmdline_user_args()[0]
	var person:Node=load("res://assets/v20/character/FY-F-01.glb").instantiate();root.add_child(person)
	rig=person.find_children("*","Skeleton3D",true,false)[0]
	var palette:=make_poses()
	var remap:Array[int]=[]
	for joint:String in JSON.parse_string(FileAccess.get_file_as_string(stage+"/joints.json")):
		var b:=rig.find_bone(joint);assert(b>=0);remap.append(b)
	for model:String in ["marche","barley","gallery"]:
		var img:=Image.load_from_file(stage+"/"+model+".png");img.generate_mipmaps()
		var tex:=ImageTexture.create_from_image(img)
		ResourceSaver.save(tex,OUT+model+"-atlas.res",ResourceSaver.FLAG_COMPRESS)
		var mat:=ShaderMaterial.new();mat.shader=SHADER;mat.set_shader_parameter("pose_palette",palette)
		mat.set_shader_parameter("tailoring",load(OUT+model+"-atlas.res"))
		ResourceSaver.save(mat,OUT+model+".tres")
		mat=load(OUT+model+".tres")
		for lod:String in ["near","mid","far"]:mesh_file(model,lod,mat,remap)
		print("Baked ",model)
	person.free();quit()
