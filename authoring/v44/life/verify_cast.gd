extends SceneTree
## Inspect the actual resources mounted by the ambient renderer.
func _initialize()->void:run.call_deferred()
func v3(p:Vector3)->Array:return [p.x,p.y,p.z]
func posed(img:Image,rig:Skeleton3D,bone:String,row:int)->Vector3:
	var b:=rig.find_bone(bone);var p:=rig.get_bone_global_rest(b).origin;var h:=Vector4(p.x,p.y,p.z,1.)
	var result:=Vector3.ZERO
	for k in 3:
		var c:=img.get_pixel(b*3+k,row);result[k]=h.dot(Vector4(c.r,c.g,c.b,c.a))
	return result
func run()->void:
	var result:Dictionary={};var failures:Array=[]
	var model:Node=load("res://assets/v20/character/FY-F-01.glb").instantiate();root.add_child(model)
	var rig:Skeleton3D=model.find_children("*","Skeleton3D",true,false)[0]
	var mesh_by_name:Dictionary={}
	for wardrobe:String in ["marche","barley","gallery"]:
		var counts:Array=[]
		for suffix:String in ["","-mid","-far"]:
			var path:="res://assets/v44/life/"+wardrobe+suffix+".res"
			var mesh:=load(path) as ArrayMesh;var material:=mesh.surface_get_material(0)
			var tris:=mesh.surface_get_array_index_len(0)/3
			counts.append(tris)
			if mesh.get_surface_count()!=1 or not material.get_shader_parameter("tailoring") or not material.get_shader_parameter("pose_palette"):failures.append(path)
		if counts[0]<=counts[1] or counts[1]<=counts[2]:failures.append(wardrobe+" LOD")
		mesh_by_name[wardrobe]=counts
	result["triangles_by_distance"]=mesh_by_name;result["source_joints"]=rig.get_bone_count()
	var img:Image=load("res://assets/v44/life/gestures.res").get_image()
	if not img or img.is_empty():
		result["joint_readback"]="unavailable on this backend"
	else:
		result["pose_image"]=[img.get_width(),img.get_height()]
		var poses:Dictionary={}
		for clip:int in [0,1,3,8,9,10,11,12]:
			var hand_origin:=posed(img,rig,"rightHand",clip*12);var fingertip:=posed(img,rig,"rightIndexDistal",clip*12)
			var hand_range:=0.;var tip_range:=0.;var forehead_distance:=INF;var floor_range:=[INF,-INF]
			for frame in 12:
				var row:=clip*12+frame;var hand:=posed(img,rig,"rightHand",row)
				hand_range=maxf(hand_range,hand_origin.distance_to(hand));tip_range=maxf(tip_range,fingertip.distance_to(posed(img,rig,"rightIndexDistal",row)))
				forehead_distance=minf(forehead_distance,hand.distance_to(posed(img,rig,"head",row)))
				floor_range[0]=minf(floor_range[0],posed(img,rig,"hips",row).y);floor_range[1]=maxf(floor_range[1],posed(img,rig,"hips",row).y)
			poses[clip]={"right_wrist_excursion_m":hand_range,"index_tip_excursion_m":tip_range,"closest_wrist_to_head_joint_m":forehead_distance,"hip_height_m":floor_range}
			if clip in [8,9,11,12] and hand_range<.045:failures.append("static hand "+str(clip))
		result["joint_measurements"]=poses
	var table=preload("res://assets/v44/life/timetable.gd").new()
	var local:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/v43/life/visits.json"))
	var ids:Dictionary={};var new_models:Dictionary={}
	for part:Array in local.sectors.values():
		for r:Array in part:
			var kind:String=table.edition(r[0],r[2],r[6])
			ids[r[0]]=true
			if kind in table.TAILORED:new_models[kind]=int(new_models.get(kind,0))+1
	var travel:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/v44/life/tours.json"))
	table.load_rows(travel)
	for i in table.routes.size():
		var r:Dictionary=table.prepared(i);ids[r.id]=true
		if r.model in table.TAILORED:new_models[r.model]=int(new_models.get(r.model,0))+1
	result["distinct_ambient_ids"]=ids.size();result["new_outfits_by_id"]=new_models;result["errors"]=failures
	var f:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);f.store_string(JSON.stringify(result,"  "));f.close()
	print("V44 cast ",JSON.stringify(result));model.free();quit(0 if failures.is_empty() else 2)
