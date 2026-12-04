extends "res://authoring/v43/life/survey_tours.gd"
## A counter still has the same employee, work, heading and store. Prefer
## retaining the endpoint, then shortening approach, then a small lateral fit.
var changes:Dictionary={}
var not_fitted:Array=[]
func prepare_survey(groups:Dictionary)->void:
	var adjusting:Dictionary={}
	for floor_rows:Array in groups.values():
		for s:Dictionary in floor_rows:adjusting[s.station]=true
	for r in js("res://source/gameplay/identity-sites.json").records:
		var a:=Vector3(r[0],r[1],r[2]);reserve(a,a+Vector3(r[3],0,r[4]),.31)
	for person:Dictionary in js("res://source/v19/shoppers.json").people:
		var ps:Array=person.get("path",[person.p]);if ps.is_empty():ps=[person.p]
		for i in ps.size():reserve(v(ps[i]),v(ps[(i+1)%ps.size()]),.36)
		for dest:String in ["home_point","seat_point","browse_point","stand_point"]:
			if person.has(dest):reserve(v(person.p),v(person[dest]),.36)
	for rows:Array in js("res://assets/v42/life/visits.json").sectors.values():
		for r:Array in rows:
			if not adjusting.has(r[0]):reserve(v(r[3]),v(r[4]),.43)
func fit(s:Dictionary):
	var a:=v(s.a);var b:=v(s.b)
	var f:=Vector3(-sin(s.yaw),0.,-cos(s.yaw));var side:=Vector3(f.z,0,-f.x)
	for offset:float in [0.,.22,-.22,.43,-.43,.68,-.68,.92,-.92,1.18,-1.18]:
		for step:float in [0.,-.18,.18,-.36,.36,-.59,.59]:
			var end:=b+side*offset+f*step
			for fraction:float in [1.,.76,.47,.23,.0]:
				var start:=end+(a-b)*fraction
				if apart(start,end) and supported(start,end):
					start.y=floor_y(start);end.y=floor_y(end)
					reserve(start,end,.43)
					return [arr(start),arr(end)]
	return []
func process_floor(key:String,rows:Array,_grid:Dictionary)->void:
	for r:Dictionary in rows:
		var replacement:Array=fit(r)
		if replacement.is_empty():not_fitted.append(r.station)
		else:changes[r.station]=replacement
	print("WORKSTATIONS ",key," ",changes.size()," checked, ",not_fitted.size()," unresolved")
func result_doc()->Dictionary:return {"corrections":changes,"unresolved":not_fitted}
