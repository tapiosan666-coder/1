extends RefCounted
## Actor-local attention and timed action phrases. The same signals drive all close rigs.
## Preview scripts can seek directly to a beat without advancing an animation controller.
var yaw:=0.
var pitch:=0.
var reach:=0.
var palm:=0.
var speak:=0.
var interest:=0.
var next_heading:=0.

static func envelope(t:float,start:float,peak:float,release:float,end:float)->float:
 return smoothstep(start,peak,t)*(1.-smoothstep(release,end,t))

func update(actor,dt:float)->void:
 var role:String=actor.activity
 var seed_value:float=float(actor.record.get("phase",0.))
 var time:float=actor.clock+seed_value*.673
 var head_yaw:=0.
 var head_pitch:=0.
 reach=0.;palm=0.;speak=0.;interest=0.
 var game=actor.game
 if role=="browse":
  # Read one shelf, examine the item, then lower the hand before moving to the next.
  var t:=fposmod((float(actor.activity_time) if actor.record.get("browse_cycle",false) else time),7.)
  reach=envelope(t,1.22,2.28,3.55,4.68)
  head_yaw=lerpf(.20,-.13,smoothstep(.2,1.38,t))+.20*smoothstep(4.85,6.72,t)
  head_pitch=.08+.13*reach;interest=reach*.52
 elif role=="conversation":
  var turn_time:=time
  var partner: String=str(actor.record.get("partner_id",""))
  if not partner.is_empty() and game!=null and game.shoppers_v18!=null and game.shoppers_v18.has_method("active_actor"):
   var other=game.shoppers_v18.active_actor(partner)
   if other!=null:
    var local:Vector3=actor.to_local(other.global_position)
    head_yaw=clampf(atan2(-local.x,-local.z),-.55,.55)
    # Neighbours are born by the streaming system at different times. Use one shared clock.
    var first:bool=str(actor.record.id)<partner
    var common:float=game.shoppers_v18.simulated_seconds
    turn_time=common+(0. if first else 3.8)
  var talk:=fposmod(turn_time,7.6)
  var phrase:=envelope(talk,.08,.42,2.84,3.42)
  palm=phrase*(.36+.64*envelope(talk,.55,1.09,1.32,2.12))
  speak=phrase*(.18+.82*absf(sin(10.2*talk+.34*sin(talk*4.3))))
  var nod:=envelope(talk,4.26,4.56,4.64,4.97)
  head_pitch=.10*nod-.028*palm;interest=.53*phrase+.16*nod
 elif role=="walking" or role in ["approach_seat","approach_display","leave_seat","leave_display"]:
  head_yaw=clampf(next_heading,-.45,.45)*.69
 elif role=="information":
  var page:=fposmod(time,8.8)
  head_yaw=.17-.30*smoothstep(.6,4.8,page)
  head_pitch=-.08+.16*smoothstep(4.2,6.7,page)
 elif role=="event":
  head_yaw=.21*sin(time*.32);head_pitch=-.065;interest=.29
 elif role in ["seated","seated_static"]:
  head_pitch=.043+.043*sin(time*.39)
  head_yaw=.14*sin(time*.37);interest=.15
 if game!=null and game.player!=null and role!="conversation" and role!="browse":
  var visitor:Vector3=actor.to_local(game.player.global_position)
  var distance:=Vector2(visitor.x,visitor.z).length()
  if absf(visitor.y)<1.15 and distance>.7 and distance<4.2 and visitor.z<-.17:
   var glance:=envelope(fposmod(time,6.4),.32,.67,1.72,2.48)*(1.-smoothstep(2.3,4.2,distance))
   head_yaw=lerpf(head_yaw,clampf(atan2(-visitor.x,-visitor.z),-.55,.55),glance)
   head_pitch=lerpf(head_pitch,0.,glance)
 var settle:=1.-exp(-minf(dt,.25)*7.5)
 yaw=lerp_angle(yaw,head_yaw,settle);pitch=lerpf(pitch,head_pitch,settle)
