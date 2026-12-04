extends "res://authoring/v42/life/survey.gd"
## A final rejection pass against the current-version installed solids (including
## the rebuilt C wings). The original route survey separately checks support.
func obstruction(a:Vector3,b:Vector3,height:float=1.77,foot:float=.045)->bool:
	shape.height=height
	query.motion=Vector3.ZERO
	query.transform=Transform3D(Basis.IDENTITY,a+Vector3.UP*(height*.5+foot))
	if not space.intersect_shape(query,1).is_empty():return true
	query.motion=b-a
	if query.motion.length_squared()>.00001 and space.cast_motion(query)[0]<.9999:return true
	query.motion=Vector3.ZERO
	query.transform.origin=b+Vector3.UP*(height*.5+foot)
	return not space.intersect_shape(query,1).is_empty()
func run()->void:
	var a:=OS.get_cmdline_user_args();if a.size()<3 or a.size()>4:quit(2);return
	var doc:Dictionary=js(a[0]);world=root.world_3d;shape.radius=.32;shape.height=1.77;query.shape=shape;query.collision_mask=1
	var manifests:Array=[]
	for bucket:String in ["retail","commons","horology","resort","gardens","market"]:
		var f:="res://assets/v43/"+bucket+"/index.json"
		if FileAccess.file_exists(f):
			manifests.append([f,FileAccess.get_sha256(f)])
			for descriptor in js(f):
				if descriptor is Array and descriptor[0] is String:install(descriptor[0])
	await physics_frame;await physics_frame
	space=world.direct_space_state;var passed:Array=[];var lost:Array=[];var static_conflicts:Array=[]
	for route:Dictionary in doc.routes:
		var okay:=true;var ps:Array=route.points
		for i in ps.size()-1:
			if obstruction(v(ps[i]),v(ps[i+1])):okay=false;break
		if okay:passed.append(route)
		else:lost.append([route.wing_floor,route.stops])
	var registry:String=a[3] if a.size()==4 else "res://assets/v42/life/visits.json"
	var visits:Dictionary=js(registry)
	for sector_rows:Array in visits.sectors.values():
		for row:Array in sector_rows:
			var sit:bool=row[1] in ["eat","rest"]
			if obstruction(v(row[3]),v(row[4]),1.0 if sit else 1.77,.56 if sit else .045):static_conflicts.append([row[0],row[1],row[3],row[4]])
	var audit:={"validated_local_registry":registry,"additional_manifests":manifests,"new_scene_count":loaded.size(),"new_static_bodies":bodies.size(),"raw_paths":doc.routes.size(),"rejected_paths":lost,"v42_activity_conflicts":static_conflicts}
	var output_file:=FileAccess.open(a[2],FileAccess.WRITE);output_file.store_string(JSON.stringify(audit));output_file.close()
	doc.routes=passed;output_file=FileAccess.open(a[1],FileAccess.WRITE);output_file.store_string(JSON.stringify(doc));output_file.close()
	print("FRESH SOLIDS ",bodies.size()," route candidates rejected ",lost.size()," existing activity intersections ",static_conflicts.size())
	for body:RID in bodies:PhysicsServer3D.free_rid(body)
	bodies.clear();shape_refs.clear();quit()
