extends RefCounted
## Make passing decisions beside the real player. Use the previous submitted
## pedestrian pose; a shopper that is unloaded has no per-frame neighbour AI.
const SPACING:=.69
const HORIZON:=1.65
const RADIUS:=.29
const BIN:=2.3
var shape:=CapsuleShape3D.new()
var query:=PhysicsShapeQueryParameters3D.new()
var decisions:=0
var yielded:=0
var sidesteps:=0
var floor_rejections:=0
var observed_pairs:=0
var tick:=0
func _init()->void:
	shape.radius=RADIUS;shape.height=1.64;query.shape=shape;query.collision_mask=1;query.margin=.009
func cell(p:Vector3)->Vector2i:return Vector2i(floori(p.x/BIN),floori(p.z/BIN))
func can_pass(space:PhysicsDirectSpaceState3D,p:Vector3,step:Vector3,ignore:Array[RID])->bool:
	# Do not send an NPC into a counter, out over a stairwell, or down a step.
	var next:=p+step
	var floor_hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(next+Vector3.UP*.29,next-Vector3.UP*.22,1,ignore))
	if floor_hit.is_empty() or floor_hit.normal.y<.94 or absf(floor_hit.position.y-p.y)>.13:return false
	query.exclude=ignore
	query.transform=Transform3D(Basis.IDENTITY,p+Vector3.UP*.93)
	query.motion=step
	if space.cast_motion(query)[0]<.999:return false
	query.motion=Vector3.ZERO;query.transform.origin=next+Vector3.UP*.93
	return space.intersect_shape(query,1).is_empty()
func update(rows:Array[Dictionary],eye:Vector3,space:PhysicsDirectSpaceState3D,ignore:Array[RID])->void:
	tick+=1
	var grid:Dictionary={}
	for actor:Dictionary in rows:
		actor["wait_for_person"]=false
		if int(actor.get("hold_lane_until",0))<tick:actor["passing_target"]=Vector3.ZERO
		if not actor.has("ground_pos") or actor.ground_pos.distance_squared_to(eye)>25.*25.:continue
		var k:=cell(actor.ground_pos)
		if not grid.has(k):grid[k]=[]
		grid[k].append(actor)
	for actor:Dictionary in rows:
		if actor.get("last_clip",-1)!=1 or not actor.has("ground_pos"):continue
		var p:Vector3=actor.ground_pos
		if p.distance_squared_to(eye)>25.*25.:continue
		var direction:Vector3=actor.facing
		var k:=cell(p);var best:=INF;var who:Dictionary={}
		for dx in [-1,0,1]:
			for dz in [-1,0,1]:
				for other:Dictionary in grid.get(k+Vector2i(dx,dz),[]):
					if other.id==actor.id:continue
					var delta:Vector3=other.ground_pos-p
					if absf(delta.y)>.72:continue
					delta.y=0.
					var ahead:=direction.dot(delta)
					if ahead<-.07 or ahead>HORIZON:continue
					var lateral:float=(delta-direction*ahead).length()
					if lateral>SPACING:continue
					var measure:=delta.length_squared()
					if measure<best:best=measure;who=other
		if who.is_empty():continue
		observed_pairs+=1
		var other_walking:bool=who.last_clip==1
		var road_axis:=Vector3(-direction.z,0.,direction.x)
		# For opposing walkers this sends each to their own right. When moving
		# in the same direction, follow/wait rather than oscillate around them.
		if other_walking and direction.dot(who.facing)>.55:
			if best<.96:actor.wait_for_person=true;yielded+=1
			continue
		var shift:=road_axis*(.45 if other_walking else .74)
		var nominal:Vector3=actor.get("base_pos",p)
		# Test the target lane relative to the nominal centreline, even if a
		# prior decision has already put this visitor halfway into that lane.
		if not other_walking and shift.dot(who.ground_pos-p)>.03:shift=-shift
		if can_pass(space,p,nominal+shift+direction*.34-p,ignore):
			actor.passing_target=shift;actor["hold_lane_until"]=tick+9;sidesteps+=1
		elif can_pass(space,p,nominal-shift+direction*.34-p,ignore):
			actor.passing_target=-shift;actor["hold_lane_until"]=tick+9;sidesteps+=1
		else:
			floor_rejections+=1
			# Never force a lateral movement on a narrow stair. Slow the
			# approaching walker when the other occupant is close.
			if best<1.05:actor.wait_for_person=true;yielded+=1
		decisions+=1
