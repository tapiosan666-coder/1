extends "res://assets/v43/life/timetable.gd"
## Daily trips keep the same home, local choices and identity. Some outings have
## a third option that uses the two actual doorways at the ends of a connector.
const TAILORED:=["marche","barley","gallery"]
func edition(id:String,base:String,seed_value:int)->String:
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
		d["period"]=maxf(float(d.get("shift_length",d.duration)),third.duration)+.25
		d.bounds=d.bounds.merge(third.bounds)
		var home:=d.duplicate();home.erase("alternative");home.erase("excursion");home.phase_offset=0.
		d["home_walk"]=home
		if d.has("alternative"):d.alternative.phase_offset=0.
	return d
func pose(d:Dictionary,clock:float)->Array:
	if not d.has("excursion"):return super.pose(d,clock)
	var local:=clock+float(d.phase_offset)
	var shift:=floori(local/float(d.period))
	var chance:=absi(hash(Vector2i(d.seed,shift)))%100
	var pick:Dictionary=d.excursion if chance<58 else d.alternative if d.has("alternative") and chance<80 else d.home_walk
	var t:=fposmod(local,float(d.period))
	if t>=float(pick.duration):return [pick.a,pick.angles[0],0,fposmod(t*.2,1.),.2]
	return super.pose(pick,t)
