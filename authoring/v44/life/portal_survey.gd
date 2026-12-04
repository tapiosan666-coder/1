extends "res://authoring/v43/life/survey_tours.gd"
## Reconnect signed v43 shopping stops to stair entrances. Every output
## ground segment stays on a Jolt-tested floor for its entire length.
func accessible_node(graph:Graph,p:Vector3)->int:
	var opts:Array=[]
	var plane:=Vector2(p.x,p.z)
	for id:int in graph.get_point_ids():
		var dist:=graph.get_point_position(id).distance_squared_to(plane)
		if dist<225.:opts.append([dist,id])
	opts.sort_custom(func(a,b):return a[0]<b[0])
	for opt:Array in opts:
		if graph.clear_node(opt[1]) and supported(p,graph.world(opt[1])):return int(opt[1])
	return -1
func process_floor(key:String,rows:Array,grid:Dictionary)->void:
	var graph:=Graph.new();graph.setup(grid,self)
	var targets:Dictionary={}
	var groups:Array=[]
	for r:Dictionary in rows:
		var p:=v(r.entry)
		if not floor_hit(p) or not sweep(p,p):continue
		var j:=accessible_node(graph,p)
		var d:={"id":r.id,"p":p,"node":j,"look":float(r.get("look",0.)),"kind":r.kind,"targets":r.get("targets",[])}
		if r.kind=="portal":groups.append(d)
		else:targets[r.id]=d
	var n0:=route_rows.size()
	for portal:Dictionary in groups:
		var n:=0
		for t:String in portal.targets:
			if not targets.has(t):continue
			var dest:Dictionary=targets[t]
			var trip:Dictionary
			if supported(portal.p,dest.p):
				trip={"stops":[portal.id,dest.id],"points":[arr(portal.p),arr(dest.p)],"look":[0.,dest.look]}
			elif portal.node>=0 and dest.node>=0:trip=make_route(graph,portal,dest)
			if trip.is_empty():continue
			trip["wing_floor"]=key;route_rows.append(trip);n+=1
			if n>=3:break
	counters[key]=route_rows.size()-n0
	print("LINKS44 ",key," ",counters[key])
