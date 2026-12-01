extends Control
var mode
var dial_floor:=0
var cached_revision:=-1
var cached_floor:=-100
var cached_size:=Vector2.ZERO
var marker:PlayerMarker

class PlayerMarker extends Node2D:
 var point:=Vector2.INF
 var heading:=Vector2.ZERO
 func set_marker(p:Vector2,direction:Vector2)->void:
  if p==point and heading==direction:return
  point=p;heading=direction;queue_redraw()
 func _draw()->void:
  if not point.is_finite():return
  draw_circle(point,3.5,Color.WHITE)
  draw_line(point,point+heading*10.,Color.WHITE,1.8)

func _ready()->void:
 marker=PlayerMarker.new()
 add_child(marker)

func refresh()->void:
 if cached_revision!=mode.snapshot_revision or cached_floor!=dial_floor or cached_size!=size:
  cached_revision=mode.snapshot_revision;cached_floor=dial_floor;cached_size=size;queue_redraw()
 var small:bool=mode.snap_radius>0.
 var origin:Vector3=mode.snap_center if small else Vector3(175.,0.,-125.)
 var radius:float=mode.snap_radius+2. if small else 580.
 var factor:float=(minf(size.x,size.y)-14.)/(2.*radius)
 var player:Vector3=mode.game.player.position
 var q:=size*.5+Vector2(player.x-origin.x,player.z-origin.z)*factor
 var direction:Vector3=-mode.game.player.global_basis.z
 marker.set_marker(q if Rect2(Vector2.ZERO,size).has_point(q) else Vector2.INF,Vector2(direction.x,direction.z))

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
