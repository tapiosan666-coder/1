extends RefCounted
## Immutable timetable; a visitor's location is independent of camera, floor
## residency, and F12 visibility. Legs use the same capsule-proven polyline
## forwards and in reverse. Stop strings are actual store or common-area IDs.
const Wardrobe := {"barista":"counterlead","cashier":"cashiercap","reader":"curator","visitor":"courier","linen":"raincoat","jacket":"ceramist","market":"provisioner","clerk":"stockhand","diner":"weekender"}
var routes:Array=[]
var bins:Dictionary={}
var cache:Dictionary={}
func load_rows(data:Dictionary)->void:
	routes=data.routes
	bins=data.sectors
func edition(id:String,base:String,seed_value:int)->String:
	if id=="A1F-001/counter" or seed_value%10 in [0,1,2,3,4,5]:
		return Wardrobe.get(base,base)
	return base
func mesh_path(model:String)->String:
	if model.ends_with("-far"):return "res://assets/v43/life/"+model+".res"
	var core:=model.trim_suffix("-mid")
	return ("res://assets/v43/life/" if core in Wardrobe.values() else "res://assets/v42/life/")+model+".res"
func bin_ids(x:int,z:int)->Array:return bins.get("%d,%d"%[x,z],[])
func prepared(idx:int)->Dictionary:
	if cache.has(idx):return cache[idx]
	var row:Dictionary=routes[idx]
	var d:=itinerary(row)
	if row.has("alternative"):
		var alt:Dictionary=row.alternative.duplicate()
		for field in ["id","seed","wardrobe"]:alt[field]=row[field]
		d["alternative"]=itinerary(alt)
		d["shift_length"]=maxf(d.duration,d.alternative.duration)+.75
		d.bounds=d.bounds.merge(d.alternative.bounds)
	cache[idx]=d
	return d
func itinerary(row:Dictionary)->Dictionary:
	var points:=PackedVector3Array()
	for p:Array in row.points:
		points.append(Vector3(p[0],p[1],p[2]))
	var track:=PackedFloat32Array([0.])
	var bounds:=AABB(points[0],Vector3.ZERO)
	for i in range(1,points.size()):
		track.append(track[-1]+points[i-1].distance_to(points[i]));bounds=bounds.expand(points[i])
	var seed_value:int=row.seed;var speed:=.91+float(seed_value%32)*.012
	var times:=PackedFloat32Array();var activities:=PackedInt32Array()
	var start:=PackedFloat32Array();var end:=PackedFloat32Array();var headings:=PackedFloat32Array()
	var cycle:=0.;var sequence:Array=[]
	for i in row.stop_nodes.size():sequence.append(i)
	for i in range(row.stop_nodes.size()-2,0,-1):sequence.append(i)
	for seq in sequence.size():
		var a:int=sequence[seq];var b:int=sequence[(seq+1)%sequence.size()]
		var mark:float=track[int(row.stop_nodes[a])];var goal:float=track[int(row.stop_nodes[b])]
		var act:=2 if str(row.stops[a]).contains("-") and not str(row.stops[a]).contains("_") else 10
		# Different people linger for different amounts at each window. Distances
		# and stop identifiers remain identical after teleport, unload, or return.
		cycle+=6.+float((seed_value+3571*a)%93)*.13
		times.append(cycle);activities.append(act);start.append(mark);end.append(mark);headings.append(float(row.look[a]))
		cycle+=absf(goal-mark)/speed+.65
		times.append(cycle);activities.append(1);start.append(mark);end.append(goal);headings.append(0.)
	var model:String=row.wardrobe
	var d:={"id":row.id,"model":model,"seed":seed_value,"fair":false,"role":"shopping_trip","clip":2,"scale":.925+float(seed_value%119)*.001,
		"model_yaw":PI if model in ["field","atelier","harbor"] else 0.,"a":points[0],"b":points[0],"length":track[-1],"travel":0.,"duration":cycle,
		"yaw":0.,"bounds":AABB(bounds.position-Vector3(.8,.05,.8),bounds.size+Vector3(1.6,2.2,1.6)),
		"points":points,"track":track,"times":times,"activities":activities,"begins":start,"ends":end,"angles":headings,"speed":speed,
		"phase_offset":float(seed_value%8191)*.41,"stops":row.stops}
	return d
func point(d:Dictionary,at:float)->Vector3:
	var tr:PackedFloat32Array=d.track
	var j:=clampi(tr.bsearch(at),1,tr.size()-1)
	return d.points[j-1].lerp(d.points[j],clampf((at-tr[j-1])/maxf(.00001,tr[j]-tr[j-1]),0.,1.))
func pose(d:Dictionary,clock:float)->Array:
	var local:=clock+float(d.phase_offset)
	if d.has("alternative"):
		# At their home stop visitors choose a destination for each outing.
		# Hashing the outing number permits exact reconstruction after unloading.
		var shift:float=d.shift_length
		var outing:=floori(local/shift)
		var preference:=absi(hash(Vector2i(int(d.seed),outing)))%100
		var alternate:bool=preference<(35+int(d.seed)%26)
		if alternate:d=d.alternative
		local=fposmod(local,shift)
		if local>=float(d.duration):
			return [d.points[0],d.angles[0],2,fposmod(local*.20,1.),.20]
	var t:=fposmod(local,float(d.duration))
	var times:PackedFloat32Array=d.times
	var i:=mini(times.bsearch(t),times.size()-1)
	var a:float=d.begins[i];var b:float=d.ends[i];var length:float=absf(b-a)
	var since:float=t-(0. if i==0 else times[i-1]);var clip:int=d.activities[i]
	var rate:float=.18+float(int(d.seed)%14)*.005
	if clip!=1:
		return [point(d,a),float(d.angles[i]),clip,fposmod(t*rate,1.),rate]
	var dur:float=times[i]-(0. if i==0 else times[i-1])
	var ramp:=minf(.65,dur*.23);var dir:=signf(b-a)
	var speed:=length/(dur-ramp);var progress:=0.;var now_speed:=speed
	if since<ramp:
		now_speed=speed*since/ramp;progress=.5*now_speed*since
	elif since>dur-ramp:
		now_speed=speed*(dur-since)/ramp;progress=length-.5*now_speed*(dur-since)
	else:progress=speed*(since-ramp*.5)
	var at:=a+dir*progress
	var pos:=point(d,at)
	var forward:=point(d,clampf(at+dir*.32,0.,float(d.length)))-point(d,clampf(at-dir*.17,0.,float(d.length)))
	var yaw:=atan2(-forward.x,-forward.z)
	# Turn in place during the first/last fraction of a stride so the visitor
	# can actually look towards merchandise rather than stare along the corridor.
	if since<.52:yaw=lerp_angle(d.angles[(i-1+times.size())%times.size()],yaw,smoothstep(0.,.52,since))
	if dur-since<.52:yaw=lerp_angle(yaw,d.angles[(i+1)%times.size()],1.-smoothstep(0.,.52,dur-since))
	var step:float=preload("res://shopper_gait_v40.gd").CYCLE_METRES*float(d.scale)
	return [pos,yaw,1,fposmod(progress/step,1.),now_speed/step]
