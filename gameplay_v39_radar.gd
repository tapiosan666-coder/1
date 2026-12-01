extends Control
var mode
var dial_floor:=0
func _draw()->void:
 if not mode or not mode.active or mode.snap_left<=0.:return
 var small:bool=mode.snap_radius>0.
 var frame:=Rect2(Vector2.ZERO,size)
 draw_rect(frame,Color(.036,.074,.094,.92))
 var center:=size*.5
 draw_line(Vector2(center.x,8),Vector2(center.x,size.y-8),Color(.38,.55,.55,.45))
 draw_line(Vector2(8,center.y),Vector2(size.x-8,center.y),Color(.38,.55,.55,.45))
 var origin:Vector3=mode.snap_center if small else Vector3(175.,0.,-125.)
 var radius:float=mode.snap_radius+2. if small else 580.
 var factor:float=(minf(size.x,size.y)-14.)/(2.*radius)
 for p in mode.snap_points:
  if not small and clampi(roundi(p.y/5.45),-1,3)!=dial_floor:continue
  var xy:Vector2=center+Vector2(p.x-origin.x,p.z-origin.z)*factor
  if frame.grow(-3.).has_point(xy):
   draw_circle(xy,2.8 if small else 1.15,Color("e8ba76") if small and absf(p.y-origin.y)>1.5 else Color("a1e9cb"))
 var player:Vector3=mode.game.player.position
 var q:=center+Vector2(player.x-origin.x,player.z-origin.z)*factor
 if frame.has_point(q):
  var direction:Vector3=-mode.game.player.global_basis.z
  draw_circle(q,3.5,Color.WHITE);draw_line(q,q+Vector2(direction.x,direction.z)*10,Color.WHITE,1.8)
