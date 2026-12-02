extends RefCounted
## Walkable 60 cm samples from a bench reader to the existing elevator call apron.
static func route(space:PhysicsDirectSpaceState3D,at:Vector3,normal:Vector3,lift:Dictionary)->PackedVector2Array:
 var start:=Vector2(at.x,at.z)+Vector2(normal.x,normal.z)*1.21
 var goal:=Vector2(lift.door_xz[0],lift.door_xz[2])-Vector2(lift.inside[0],lift.inside[1])*1.24
 var lower:=start.min(goal)-Vector2.ONE*7.
 var upper:=start.max(goal)+Vector2.ONE*7.
 var grid:=AStarGrid2D.new()
 grid.cell_size=Vector2.ONE*.60
 grid.offset=lower
 grid.region=Rect2i(Vector2i.ZERO,Vector2i(((upper-lower)/.60).ceil())+Vector2i.ONE)
 grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
 grid.update()
 var capsule:=CapsuleShape3D.new()
 capsule.radius=.34;capsule.height=1.78
 var body:=PhysicsShapeQueryParameters3D.new()
 body.shape=capsule;body.collision_mask=1
 var right:=Vector2(normal.z,-normal.x)
 var facing:=Vector2(normal.x,normal.z)
 for x in grid.region.size.x:
  for y in grid.region.size.y:
   var id:=Vector2i(x,y)
   var point:=grid.get_point_position(id)
   var offset:=point-Vector2(at.x,at.z)
   if absf(offset.dot(right))<1.32 and offset.dot(facing)>-.91 and offset.dot(facing)<.59:
    grid.set_point_solid(id);continue
   var p:=Vector3(point.x,at.y,point.y)
   var ground:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.18,p-Vector3.UP*.17,1))
   body.transform=Transform3D(Basis.IDENTITY,p+Vector3.UP*.935)
   if ground.is_empty() or ground.normal.y<.88 or not space.intersect_shape(body,1).is_empty():grid.set_point_solid(id)
 var from:=Vector2i(((start-lower)/.60).round())
 var to:=Vector2i(((goal-lower)/.60).round())
 if grid.is_point_solid(from) or grid.is_point_solid(to):return PackedVector2Array()
 return grid.get_point_path(from,to)
static func arrow(path:PackedVector2Array,normal:Vector3)->String:
 var chosen:=path[-1]
 for p in path:
  if p.distance_to(path[0])>=2.15:
   chosen=p;break
 var v:Vector2=chosen-path[0]
 var a:=atan2(v.dot(Vector2(normal.z,-normal.x)),v.dot(-Vector2(normal.x,normal.z)))
 var directions:=["↑","↗","→","↘","↶","↙","←","↖"]
 return directions[posmod(roundi(a/(PI*.25)),8)]
