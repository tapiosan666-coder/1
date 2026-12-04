extends "res://assets/v43/life/timetable.gd"
## Daily trips keep the same home, local choices and identity. Some outings have
## a third option that uses the two actual doorways at the ends of a connector.
const TAILORED:=["marche","barley","gallery"]
func edition(id:String,base:String,seed_value:int)->String:
	if id in ["C_RF_209-serve-314","C_RF_209-sit-311","C_RF_209-order-313"]:
		return "barley" if id.contains("-serve-") else "gallery"
	if id=="A1F-001/counter" or id=="C3F-CW-3/counter":return "marche" if id.begins_with("A") else "barley"
	if seed_value%7 in [0,1]:
		if base in ["cashier","barista","market","clerk"]:return "barley" if seed_value%2 else "marche"
		if base in ["diner","visitor","atelier","harbor","field","linen","jacket","reader"]:return "gallery"
	return super.edition(id,base,seed_value)
func mesh_path(model:String)->String:
	if model.trim_suffix("-mid").trim_suffix("-far") in TAILORED:return "res://assets/v44/life/"+model+".res"
	return super.mesh_path(model)
func prepared(idx:int)->Dictionary:
	if cache.has(idx):return cache[idx]
	var d:=super.prepared(idx)
	var row:Dictionary=routes[idx]
	if d.seed%5==0:
		d.model="gallery";d.model_yaw=PI
	if row.has("excursion"):
		var touring:Dictionary=row.excursion.duplicate()
		for field in ["id","seed","wardrobe"]:touring[field]=row[field]
		var third:=itinerary(touring);third.phase_offset=0.
		d["excursion"]=third;d["crossing"]=row.excursion.crossing;d["mode"]=touring.mode;d["connector"]=touring.connector
		# Reconstruct outings without running simulations on other floors.
		# Each choice starts and finishes at the same home point.
		d.bounds=d.bounds.merge(third.bounds)
		var home:=d.duplicate();home.erase("alternative");home.erase("excursion");home.phase_offset=0.
		d["home_walk"]=home
		var options:Array[Dictionary]=[home,third]
		if d.has("alternative"):
			d.alternative.phase_offset=0.;options.append(d.alternative)
		# Schedule actual outing lengths. A cross-wing visit can be much longer
		# than a local purchase; shorter errands do not inherit its wait time.
		var codes:Array[int]=[0,1,1,1,1,0,1,0]
		if options.size()>2:codes[5]=2;codes[7]=2
		var rng:=RandomNumberGenerator.new();rng.seed=int(d.seed)
		for n in range(codes.size()-1,0,-1):
			var j:=rng.randi_range(0,n);var sw:=codes[j];codes[j]=codes[n];codes[n]=sw
		var departures:=PackedFloat32Array([0.])
		var homes:=PackedFloat32Array()
		var clock:=0.
		for code:int in codes:
			var job:Dictionary=options[code]
			var rest:=rng.randf_range(3.,19.)
			clock+=float(job.duration)+rest;departures.append(clock);homes.append(rest)
		d["outings"]=options;d["codes"]=codes;d["departures"]=departures
		d["home_rests"]=homes;d["period"]=clock
	return d
func pose(d:Dictionary,clock:float)->Array:
	if not d.has("excursion"):return super.pose(d,clock)
	var local:=fposmod(clock+float(d.phase_offset),float(d.period))
	var departures:PackedFloat32Array=d.departures
	var outing:=clampi(departures.bsearch(local,false)-1,0,d.codes.size()-1)
	var pick:Dictionary=d.outings[int(d.codes[outing])]
	var t:=local-float(departures[outing])
	if t>=float(pick.duration):return [pick.a,pick.angles[0],0,fposmod(t*.2,1.),.2]
	return super.pose(pick,t)
