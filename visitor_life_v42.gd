extends Node3D
## Ambient occupants are tied to surveyed counters, shelves, seats and companions.
## They have no scan IDs, save records or collision bodies. Offscreen residents
## are a deterministic timetable. Shopping trips visit real shops and plazas.
const NearCast=preload("res://assets/characters/near_cast.gd")
var close_cast:=NearCast.new()
const ROOT:="res://assets/v42/life/"
const Stream:=preload("res://resource_queue_v40.gd")
const RANGE:=68.0
const ADJACENT_RANGE:=36.0
const LIMIT:=52
const CELL:=32.
const Gait:=preload("res://shopper_gait_v40.gd")
# The studio SitIdle clip plants the feet at its root. Its seated hip joints
# lie 0.4015 m behind that origin throughout the 12 baked animation samples.
const STUDIO_SEAT_HIP_OFFSET:=.4015
const STUDIO:=["field","atelier","harbor"]
const BODY_WIDTH:={"counterlead":1.04,"courier":.95,"curator":1.032,"provisioner":1.085,"stockhand":1.06,"ceramist":.972}
const ACTION:={"serve":9,"stock":8,"eat":12,"order":11,"guide":10,"rest":3,"browse":2,"talk":6,"watch":0}
const DURATION:={"serve":17.,"stock":10.,"eat":22.,"order":8.,"guide":9.,"rest":30.,"browse":8.,"talk":18.,"watch":11.}
const TourData:=preload("res://assets/v44/life/timetable.gd")
const VISITS_PATH:="res://assets/v43/life/visits.json"
const TOUR_PATH:="res://assets/v44/life/tours.json"
var trips:=TourData.new()
var passing:=preload("res://assets/v44/life/passing.gd").new()
var last_passing:=-3.
var last_counter_check:=-3.
var exchanges:=0
var trips_pending:=false
var trips_ready:=false
var game
var day
var catalog_ready:=false
var catalog_pending:=false
var raw_sectors:Dictionary={}
var registered:=0
var sectors:Dictionary={}
var selected:Array[Dictionary]=[]
var drawable:Array[Dictionary]=[]
var layout_dirty:=true
var meshes:Dictionary={}
var pending:Dictionary={}
var instances:Dictionary={}
var materials:Dictionary={}
var last_forward:=Vector3.ZERO
var last_anchor:=Vector3.INF
var last_fair:=false
var clock:=0.
var last_scan:=-1.
var last_mid:=-1.
var last_far:=-1.
var enabled:=false
var near_count:=0
var far_count:=0
var mid_count:=0
var adjacent_count:=0
var drawn:=0
var batches:=0
var peak_usec:=0
var held:Dictionary={}
var view_ids:Array[String]=[]
var record_performance_poses:=false
var inspected_poses:Dictionary={}
func setup(scene:Node)->void:
 game=scene
 name="VisitorLifeV42"
func v(a:Array)->Vector3:return Vector3(a[0],a[1],a[2])
func initialise()->void:
 var path:=VISITS_PATH
 if not catalog_pending:
  if Stream.request(path,"JSON")!=OK:
   push_error("Visitor timetable could not be requested");set_process(false)
  else:catalog_pending=true
  return
 if Stream.status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:return
 var resource:=Stream.take(path) as JSON
 catalog_pending=false
 if resource==null or not resource.data is Dictionary:
  push_error("Visitor timetable is unavailable");set_process(false);return
 raw_sectors=resource.data.sectors
 registered=int(resource.data.registered)
 catalog_ready=true

func load_tours()->void:
 if not trips_pending:
  trips_pending=Stream.request(TOUR_PATH,"JSON")==OK
  return
 if Stream.status(TOUR_PATH)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:return
 var data:=Stream.take(TOUR_PATH) as JSON
 trips_pending=false;trips_ready=true
 if data==null:
  push_error("Cross-store timetable unavailable");return
 trips.load_rows(data.data)
 registered+=trips.routes.size();last_anchor=Vector3.INF

func sector(key:Vector2i)->Array:
 if sectors.has(key):return sectors[key]
 var cache:Array=[]
 var tag:="%d,%d"%[key.x,key.y]
 var data:Array=raw_sectors.get(tag,[])
 for row:Array in data:
  var a:=v(row[3]);var b:=v(row[4]);var seed_value:int=row[6]
  var distance:=a.distance_to(b)
  var travel:=distance/(.82+float(seed_value%26)*.01)
  var activity:=str(row[1]);var outfit:String=trips.edition(str(row[0]),str(row[2]),seed_value)
  var street:=not outfit in STUDIO and not outfit in TourData.TAILORED
  var scale_value:=1. if activity in ["eat","rest"] else (.92+float(seed_value%105)*.001)
  var d:={"id":str(row[0]),"role":activity,"model":outfit,"a":a,"b":b,
   "yaw":float(row[5]),"seed":seed_value,"fair":bool(row[7]),"clip":int(ACTION[activity]),
   "travel":travel,"length":distance,"walk_yaw":atan2(a.x-b.x,a.z-b.z),
   "duration":DURATION[activity]+float(seed_value%73)*.1,"scale":scale_value,
   "model_yaw":0. if street else PI,"cell":Vector2i(floori(b.x/CELL),floori(b.z/CELL))}
  if activity in ["serve","order"]:
   var code:String=d.id
   d["station"]=code.get_slice("/",0).get_slice("-"+activity+"-",0)
  d["bounds"]=AABB(a-Vector3(.85,.05,.85),Vector3(1.7,2.25,1.7)).expand(b+Vector3(.85,2.2,.85)).expand(b-Vector3(.85,.05,.85))
  cache.append(d)
 raw_sectors.erase(tag)
 sectors[key]=cache
 return cache

func refresh(eye:Vector3,fair:bool,forward:Vector3)->void:
 var candidates:Array[Dictionary]=[]
 var center:=Vector2i(floori(eye.x/CELL),floori(eye.z/CELL))
 var trip_ids:Dictionary={}
 # Keep the neighboring balcony alive over the atrium. Other floors have
 # zero representation; this pass touches only the few nearby spatial bins.
 for x in range(center.x-3,center.x+4):
  for z in range(center.y-3,center.y+4):
   for trip_id:int in trips.bin_ids(x,z):trip_ids[trip_id]=true
   for row:Dictionary in sector(Vector2i(x,z)):
    if row.fair and not fair:continue
    var p:Vector3=row.b
    var height:=absf(p.y-eye.y)
    if height>7.4:continue
    var dist:=Vector2(p.x-eye.x,p.z-eye.z).length_squared()
    var max_dist:=ADJACENT_RANGE if height>3.3 else RANGE
    if dist>max_dist*max_dist:continue
    # Behind-camera users are retained at close range. A wide margin keeps
    # walk cycles alive around peripheral vision, including during a quick turn.
    if dist>15.*15. and forward.dot((p+Vector3.UP-eye).normalized())<-.20:continue
    row["weight"]=dist+height*height*3.5
    candidates.append(row)
 # A cross-store route may intersect several bins. Sample once per nearby
 # resident; both selection and LOD use their current position at this clock.
 for idx:int in trip_ids:
  var row:=trips.prepared(idx)
  if eye.y<row.bounds.position.y-7.4 or eye.y>row.bounds.end.y+7.4:continue
  var at:Vector3=trips.pose(row,clock-float(held.get(row.id,0.)))[0]
  var height:=absf(at.y-eye.y)
  if height>7.4:continue
  var dist:=Vector2(at.x-eye.x,at.z-eye.z).length_squared()
  var max_dist:=ADJACENT_RANGE if height>3.3 else RANGE
  if dist>max_dist*max_dist:continue
  if dist>225. and forward.dot((at+Vector3.UP-eye).normalized())<-.20:continue
  row["b"]=at;row["weight"]=dist+height*height*3.5
  candidates.append(row)
 candidates.sort_custom(func(a,b):return a.weight<b.weight)
 selected.clear()
 var detailed_budget:=5
 for i in mini(LIMIT,candidates.size()):
  var row:Dictionary=candidates[i]
  selected.append(row)
  var close:bool=detailed_budget>0 and eye.distance_squared_to(row.b)<(16.*16. if row.get("quality","")=="near" else 13.*13.)
  if close:detailed_budget-=1
  var far_limit:=38. if row.get("quality","")=="far" else 43.
  var quality:="near" if close else "far" if eye.distance_squared_to(row.b)>far_limit*far_limit else "mid"
  row["quality"]=quality
  var model:String=str(row.model)+("" if close else "-"+quality)
  if not NearCast.Cast.use_original():model=NearCast.Cast.wardrobe(str(row.id))+("-far" if quality=="far" else "-mid")
  row["batch"]=model
  if not pending.has(model) and not meshes.has(model):
   if Stream.request(batch_path(model),"ArrayMesh",false,ResourceLoader.CACHE_MODE_REUSE,Stream.NORMAL)==OK:pending[model]=true
 # A teleport must not draw a stale group at the previous destination.
 for key in instances:
  instances[key].multimesh.visible_instance_count=0
 layout_dirty=true;last_anchor=eye;last_forward=forward;last_scan=clock;last_fair=fair;last_mid=-1.;last_far=-1.
func batch_path(model:String)->String:
 if NearCast.Cast.use_original():return trips.mesh_path(model)
 return "res://assets/characters/"+model+".res"
func load_completed()->void:
 for model:String in pending.keys():
  var path:=batch_path(model)
  var state:=Stream.status(path)
  if state==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
  pending.erase(model)
  if state!=ResourceLoader.THREAD_LOAD_LOADED:continue
  var mesh:=Stream.take(path) as ArrayMesh
  if mesh==null or mesh.get_surface_count()==0:continue
  meshes[model]=mesh
  materials[mesh.surface_get_material(0)]=true
  var mi:=MultiMeshInstance3D.new();mi.name=("Customers_"+model).validate_node_name()
  var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true
  mm.mesh=mesh;mm.instance_count=LIMIT;mm.visible_instance_count=0
  mi.multimesh=mm;mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
  mi.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
  add_child(mi);instances[model]=mi;mi.lod_bias=.58;last_mid=-1.;last_far=-1.;layout_dirty=true
  # Amortise activation of newly visible costume materials on a destination change.
  break

func update_layout(eye:Vector3)->void:
 var counts:Dictionary={};var bounds:Dictionary={}
 drawable.clear()
 near_count=0;mid_count=0;far_count=0;adjacent_count=0;drawn=0;view_ids.clear()
 for d:Dictionary in selected:
  var kind:String=d.batch
  if not instances.has(kind):
   var available:=""
   for suffix:String in ["-mid","-far"]:
    var key:String=str(d.model)+suffix
    if instances.has(key):available=key;break
   if available.is_empty():continue
   kind=available
  var dist:float=eye.distance_to(d.b)
  var adjacent:=absf(eye.y-float(d.b.y))>3.3
  if adjacent:adjacent_count+=1
  if kind.ends_with("-far"):far_count+=1
  elif kind.ends_with("-mid"):mid_count+=1
  else:near_count+=1
  var id:String=d.id;view_ids.append(id)
  var slot:int=counts.get(kind,0);counts[kind]=slot+1;drawn+=1
  d["render_lod"]="far" if kind.ends_with("-far") else "mid" if kind.ends_with("-mid") else "near";d["mm"]=instances[kind].multimesh;d["slot"]=slot;drawable.append(d)
  var cell_bounds:AABB=d.bounds
  if d.role=="shopping_trip":
   cell_bounds=AABB(d.b-Vector3(3.,1.5,3.),Vector3(6.,5.,6.))
  bounds[kind]=cell_bounds if not bounds.has(kind) else bounds[kind].merge(cell_bounds)
 batches=counts.size()
 for key:String in instances:
  var m:MultiMesh=instances[key].multimesh
  if counts.has(key):m.custom_aabb=bounds[key]
  m.visible_instance_count=counts.get(key,0)
 layout_dirty=false
func _ready()->void:
 add_child(close_cast)

func render_visitors(eye:Vector3,dt:float)->void:
 close_cast.begin()
 if layout_dirty:update_layout(eye)
 var middle_tick:=clock-last_mid>=.10 or last_mid<0.
 var far_tick:=last_far<0. or clock-last_far>=.20
 if far_tick:last_far=clock
 var clock_glance:=0.
 var service_cadence:=1.
 if is_instance_valid(day):
  var beat:float=day.clock_phase()
  if beat<6.4:clock_glance=smoothstep(.25,1.1,beat)*(1.-smoothstep(4.8,6.4,beat))
  service_cadence=lerpf(.90,1.11,1.-smoothstep(0.,4.,absf(float(day.hour_value)-12.6)))
 if middle_tick:last_mid=clock
 for d:Dictionary in drawable:
  var dist:float=eye.distance_to(d.b)
  var id:String=d.id;var slot:int=d.slot;var mm:MultiMesh=d.mm
  # Batched bones animate every rendered frame; distant transforms only
  # update ten times a second. The schema never creates one Node per shopper.
  if not close_cast.live.has(id) and d.render_lod=="far" and not far_tick and last_mid>=0.:continue
  if not close_cast.live.has(id) and d.render_lod!="far" and not middle_tick and dist>=21.:continue
  var advance:=clampf(clock-float(d.get("sample_clock",clock)),0.,.25) if dt>0. else 0.
  d["sample_clock"]=clock
  var walk:float=d.travel;var dwell:float=d.duration;var seed_value:int=d.seed
  var pause:=2.4+float(seed_value%47)*.1;var turn:=.67
  var state_time:=clock+float(seed_value%4639)*.019-float(held.get(id,0.))
  var clip:int=d.clip
  var rate:float=(.78+float(seed_value%29)*.012)/(3.4 if clip in [8,9,10,11,12] else 4.)
  if clip in [8,9]:rate*=service_cadence
  var phase:float=fposmod(state_time*rate,1.)
  var pos:Vector3=d.b;var angle:float=d.yaw
  if d.role=="shopping_trip":
   var sample:=trips.pose(d,clock-float(held.get(id,0.)))
   pos=sample[0];angle=sample[1];clip=sample[2];phase=sample[3];rate=sample[4]
   var to_eye:=eye-pos
   if clip==1 and absf(to_eye.y)<1.7 and Vector2(to_eye.x,to_eye.z).length_squared()<1.0 and Vector3(-sin(angle),0,-cos(angle)).dot(to_eye)>.1:
    held[id]=float(held.get(id,0.))+advance;clip=0;phase=0.;rate=.21
  elif walk>.15:
   var cycle:=walk*2.+turn*4.+dwell+pause
   var t:=fposmod(state_time,cycle)
   var returning:=false;var moving:=false;var progress:=0.
   var outward:float=d.walk_yaw
   if t<walk:
    moving=true;progress=t/walk
   elif t<walk+turn:
    angle=lerp_angle(outward,angle,smoothstep(0.,turn,t-walk));clip=0
   elif t<walk+turn+dwell:
    pass
   elif t<walk+2.*turn+dwell:
    angle=lerp_angle(angle,outward+PI,smoothstep(0.,turn,t-walk-turn-dwell));clip=0
   elif t<2.*walk+2.*turn+dwell:
    moving=true;returning=true;progress=(t-walk-2.*turn-dwell)/walk
   else:
    pos=d.a;angle=outward+PI;clip=0
    var time_at_a:=t-2.*walk-2.*turn-dwell
    angle=lerp_angle(angle,float(d.yaw),smoothstep(0.,turn,time_at_a))
    if time_at_a>turn+pause:angle=lerp_angle(d.yaw,outward,smoothstep(0.,turn,time_at_a-turn-pause))
   if moving:
    # Short acceleration and braking segments around each counter rather than
    # a constant-speed slide. Foot phase is a function of distance covered.
    var s:=clampf(progress,0.,1.);var edge:=.17
    var traveled:float=(s*s/(2.*edge) if s<edge else (1.-edge)-(1.-s)*(1.-s)/(2.*edge) if s>1.-edge else s-edge/2.)/(1.-edge)
    pos=d.b.lerp(d.a,traveled) if returning else d.a.lerp(d.b,traveled)
    angle=outward+PI if returning else outward
    var heading:=Vector3(-sin(angle),0,-cos(angle));var delta:=eye-pos
    var yield_to_player:=absf(delta.y)<1.8 and Vector2(delta.x,delta.z).length_squared()<1.18 and heading.dot(delta)>.15
    if yield_to_player:
     held[id]=float(held.get(id,0.))+advance;clip=0
    else:
     var step_length:float=(Gait.CYCLE_METRES if NearCast.Cast.use_original() else NearCast.Cast.STRIDE[NearCast.Cast.wardrobe(id)])*float(d.scale)
     clip=1;phase=fposmod(float(d.length)*traveled/step_length,1.)
     rate=float(d.length)/(walk*(1.-edge)*step_length)*clampf(minf(s,1.-s)/edge,0.,1.)
  elif clip==6:
   # The pair shares a conversational pulse but takes alternate turns.
   var other_turn:=sin((clock+float(abs(id.get_slice("-",1).hash())%9))*.75+ (PI if id.ends_with("--1") else 0.))<-.28
   if other_turn:clip=0
  if clock_glance>0. and clip in [0,2,6] and absf(pos.y-10.875)<.50:
   var dial:=Vector2(19.153-pos.x,-.423-pos.z)
   if dial.length_squared()<260.:
    angle=lerp_angle(angle,atan2(-dial.x,-dial.y),clock_glance*.76)
  if d.has("station"):
   # Enter the exchange only after both actors finish approaching the till.
   # A long counter, another floor or a wall prevents a paired interaction.
   var present:bool=clip in [9,11] and d.get("exchange_open",false)
   var engage:=move_toward(float(d.get("engagement",0.)),1. if present else 0.,advance*1.8)
   d["engagement"]=engage
   if engage>.001 and clip in [9,11]:
    angle=lerp_angle(angle,float(d.get("partner_yaw",angle)),engage)
    var cycle:=fposmod(clock*.23+float(int(d.station.hash())%901)*.013+(0. if clip==11 else .54),1.)
    # Slightly over half a cycle separates the customer's gesture and the
    # cashier's response. Interpolate around the phase wrap during greeting.
    phase=fposmod(phase+wrapf(cycle-phase,-.5,.5)*engage,1.)
    rate=lerpf(rate,.23,engage)
  d["last_clip"]=clip
  d["facing"]=Vector3(-sin(angle),0.,-cos(angle))
  d["base_pos"]=pos
  if clip==1 and d.get("wait_for_person",false):
   held[id]=float(held.get(id,0.))+advance;clip=0;rate=.20;phase=fposmod(clock*rate,1.)
  var shift:Vector3=d.get("passing_offset",Vector3.ZERO)
  shift=shift.move_toward(d.get("passing_target",Vector3.ZERO) if d.last_clip==1 else Vector3.ZERO,advance*1.7)
  d["passing_offset"]=shift
  pos+=shift
  d["ground_pos"]=pos
  var near=close_cast.borrow(id,NearCast.Cast.wardrobe(id),eye.distance_squared_to(pos))
  if near!=null:
   near.scale=Vector3.ONE*float(d.scale)
   var seated:=clip in [3,12]
   near.seat_back=0.
   var action:String="Walk" if clip==1 else "Seated" if seated else "Talk" if clip in [6,9,11] else "Browse" if clip in [2,8,10] else "Idle"
   near.perform_at(pos,angle,action,clock,advance,seated)
   mm.set_instance_transform(slot,Transform3D(Basis.from_scale(Vector3.ONE*.0001),pos-Vector3.UP*4.))
   continue
  if not NearCast.Cast.use_original():
   if clip in [3,12]:pos+=Vector3(-sin(angle),0.,-cos(angle))*.25*float(d.scale)
   var transform_:Transform3D=Transform3D(Basis(Vector3.UP,angle).scaled_local(Vector3.ONE*float(d.scale)),pos)
   mm.set_instance_transform(slot,transform_)
   mm.set_instance_custom_data(slot,Color(clip,fposmod(phase-clock*rate,1.),rate,float(seed_value%997)/997.))
   if record_performance_poses:inspected_poses[id]=[pos,clip,phase]
   continue
  if d.model in STUDIO and clip>=8:
   clip=3 if clip==12 else 6 if clip in [9,11] else 2
  if clip in [3,12] and d.model in TourData.TAILORED:
   pos+=Vector3(-sin(angle),0,-cos(angle))*.4163*float(d.scale)
  if clip==3 and d.model in STUDIO:
   pos+=Vector3(-sin(angle),0,-cos(angle))*STUDIO_SEAT_HIP_OFFSET*float(d.scale)
  var build:float=BODY_WIDTH.get(d.model,1.)
  var xf:=Transform3D(Basis(Vector3.UP,angle+float(d.model_yaw))*Basis.from_scale(Vector3(build,1.,build)*float(d.scale)),pos)
  if record_performance_poses:inspected_poses[id]=[pos,clip,phase]
  mm.set_instance_transform(slot,xf)
  mm.set_instance_custom_data(slot,Color(clip,fposmod(phase-clock*rate,1.),rate,float(seed_value%997)/997.))
 close_cast.finish()
func counter_exchanges(eye:Vector3,space:PhysicsDirectSpaceState3D,ignore:Array[RID])->void:
 var orders:Dictionary={}
 for actor:Dictionary in drawable:
  if not actor.has("station"):continue
  actor["exchange_open"]=false
  if actor.role=="order" and actor.get("last_clip",0)==11 and actor.ground_pos.distance_squared_to(eye)<26.*26.:
   orders[actor.station]=actor
 for clerk:Dictionary in drawable:
  if clerk.role!="serve" or clerk.get("last_clip",0)!=9 or not orders.has(clerk.station):continue
  var guest:Dictionary=orders[clerk.station]
  var direction:Vector3=guest.ground_pos-clerk.ground_pos
  var dist:=direction.length_squared()
  if absf(direction.y)>.35 or dist<.70*.70 or dist>5.1*5.1:continue
  var from:Vector3=clerk.ground_pos+Vector3.UP*1.49
  var ray:=PhysicsRayQueryParameters3D.create(from,from+direction,1,ignore)
  if not space.intersect_ray(ray).is_empty():continue
  var toward:=atan2(-direction.x,-direction.z)
  clerk["partner_yaw"]=toward;guest["partner_yaw"]=toward+PI
  clerk["exchange_open"]=true;guest["exchange_open"]=true;exchanges+=1
func _physics_process(_dt:float)->void:
 if not enabled or not is_instance_valid(game) or not is_instance_valid(game.player) or clock-last_passing<.125:return
 last_passing=clock
 var ignore:Array[RID]=[game.player.get_rid()]
 var eye:Vector3=game.player.global_position
 var space:=get_world_3d().direct_space_state
 passing.update(drawable,eye,space,ignore)
 if clock-last_counter_check>.34:
  last_counter_check=clock;counter_exchanges(eye,space,ignore)
func sensed_at(door:Node3D,trigger_radius:float)->bool:
 if not enabled or not is_instance_valid(game) or not is_instance_valid(game.player):return false
 if door.global_position.distance_squared_to(game.player.global_position)>85.*85.:return false
 for row:Dictionary in drawable:
  if row.role!="shopping_trip" or not row.has("ground_pos"):continue
  var p:=door.to_local(row.ground_pos)
  if absf(p.y)<1.8 and absf(p.x)<2.9 and absf(p.z)<trigger_radius:return true
 return false
func _process(dt:float)->void:
 if not is_instance_valid(game) or not is_instance_valid(game.player):return
 if not is_instance_valid(game.shoppers_v18):return
 if not is_instance_valid(day):day=game.get_node_or_null("MallDayV42")
 var on:bool=game.shoppers_v18.enabled
 if not on:
  if enabled:
   close_cast.clear_cast();hide();selected.clear();drawable.clear();layout_dirty=true;last_anchor=Vector3.INF;view_ids.clear();drawn=0;near_count=0;mid_count=0;far_count=0;adjacent_count=0;batches=0
   for model:String in pending:Stream.abandon(batch_path(model))
   pending.clear();inspected_poses.clear()
  enabled=false;return
 if not catalog_ready:initialise()
 if not catalog_ready:return
 if not trips_ready:load_tours()
 var start:=Time.get_ticks_usec()
 if not enabled:show();enabled=true
 if not game.shoppers_v18.frozen:clock+=minf(dt,.25)
 var eye:Vector3=game.player.global_position
 var fair:bool=is_instance_valid(game.commons_v16) and game.commons_v16.fair_enabled
 var cam:=get_viewport().get_camera_3d()
 var forward:Vector3=-cam.global_basis.z if is_instance_valid(cam) else Vector3.ZERO
 if last_anchor.distance_squared_to(eye)>6.*6. or clock-last_scan>.82 or last_fair!=fair or last_forward.dot(forward)<.90 and forward!=Vector3.ZERO:
  refresh(eye,fair,forward)
 if not pending.is_empty():load_completed()
 for mat:ShaderMaterial in materials:mat.set_shader_parameter("mall_time",clock)
 render_visitors(eye,0. if game.shoppers_v18.frozen else dt)
 peak_usec=maxi(peak_usec,Time.get_ticks_usec()-start)
func _exit_tree()->void:
 if catalog_pending:Stream.abandon(VISITS_PATH)
 if trips_pending:Stream.abandon(TOUR_PATH)
 for model:String in pending:Stream.abandon(batch_path(model))
func snapshot()->Dictionary:
 return {"registered":registered,"enabled":enabled,"visible":drawn,"near":near_count,"mid":mid_count,"far":far_count,
  "local_registered":registered-trips.routes.size(),"trip_registered":trips.routes.size(),
  "trip_drawn":drawable.filter(func(r):return r.role=="shopping_trip").size(),"detailed_simulated":drawable.size(),
  "active_counter_exchanges_sampled":exchanges,"passing_pairs_sampled":passing.observed_pairs,"sidestep_decisions":passing.sidesteps,"yield_decisions":passing.yielded,
  "adjacent":adjacent_count,"batches":batches,"animated":drawn,"costumes_resident":meshes.size(),
  "lod_radius_m":RANGE,"max_manager_usec":peak_usec,"sample_ids":view_ids.slice(0,8)}
