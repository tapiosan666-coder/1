extends "res://authoring/v43/life/check_additions.gd"
## Check working stations and complete excursions against the added construction,
## including the retail interiors, both bridges, C outdoor galleries and landscape.
func run()->void:
	var out:=OS.get_cmdline_user_args()[0]
	world=root.world_3d;shape.height=1.77;shape.radius=.32;query.shape=shape;query.collision_mask=1
	var catalogs:Dictionary={}
	for zone:String in ["retail","passages","resort","stream/woodland"]:
		var path:="res://assets/v44/"+zone+"/index.json"
		var rows:Array=js(path)
		catalogs[zone]={"packed_cells":rows.size(),"index_hash":FileAccess.get_sha256(path)}
		for r:Array in rows:install(r[0])
	await physics_frame;await physics_frame
	space=world.direct_space_state
	var store:Dictionary=js("res://assets/v43/life/visits.json")
	var roster:Dictionary=js("res://assets/v44/life/tours.json")
	var conflicts:Array=[];var occupied:=0;var legs:=0;var samples:=0
	for sector_rows:Array in store.sectors.values():
		for row:Array in sector_rows:
			occupied+=1
			var seated:bool=row[1] in ["eat","rest"]
			if obstruction(v(row[3]),v(row[4]),1.0 if seated else 1.77,.56 if seated else .045):
				conflicts.append({"person":row[0],"job":row[1],"start":row[3],"end":row[4]})
	for row:Dictionary in roster.routes:
		var trips:Array=[row]
		for choice:String in ["alternative","excursion"]:
			if row.has(choice):trips.append(row[choice])
		for tour:Dictionary in trips:
			legs+=1
			for i in range(tour.points.size()-1):
				var a:=v(tour.points[i]);var b:=v(tour.points[i+1])
				samples+=1
				if obstruction(a,b,1.77,.13 if abs(a.y-b.y)>.3 else .045):
					conflicts.append({"person":row.id,"trip":tour.stops,"start":arr(a),"end":arr(b)})
	var f:=FileAccess.open(out,FileAccess.WRITE)
	f.store_string(JSON.stringify({"method":"Jolt capsule sweeps against added v44 colliders only; complementary to the original floor-support and vertical-connector surveys.","cells":loaded.size(),"static_bodies":bodies.size(),"public_visitors_and_workers":occupied,"roaming_visitors":roster.routes.size(),"outings":legs,"segments":samples,"manifests":catalogs,"contacts":conflicts},"  "));f.close()
	print("v44 solids / excursions ",bodies.size()," bodies; ",samples," segments, contacts ",conflicts.size())
	for body:RID in bodies:PhysicsServer3D.free_rid(body)
	bodies.clear();shape_refs.clear();quit(0 if conflicts.is_empty() else 2)
