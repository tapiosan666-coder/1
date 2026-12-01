extends Node
## All walking-time main-thread streaming work shares one wall-clock deadline.
## Callers keep their explicit boot, destination staging, physics and UI paths.
const FRAME_US:=1800
const MIN_START_US:=80
const SAMPLE_COUNT:=512
static var measuring:Node
var slots:Dictionary={}
var current_domain:StringName
var samples:=PackedInt32Array()
var sample_cursor:=0
var frames:=0
var total_us:=0
var maximum_us:=0
var overrun_frames:=0
var total_overrun_us:=0
var collision_first_frames:=0
var last_us:=0
var registering_frame:=-1
var registration_us:=0
var total_registration_us:=0
var units:Dictionary={}

func _ready()->void:
 process_priority=950
 samples.resize(SAMPLE_COUNT)

static func submit(game:Node,domain:StringName,work:Callable,dt:float,urgent:bool=false)->bool:
 var began:=Time.get_ticks_usec()
 if game==null:return false
 var owner:=game.get_node_or_null("V30_Runtime")
 if owner==null or owner.get("stream_ready")!=true or owner.is_traveling():return false
 var shared:=owner.get_node_or_null("WalkStreamBudget")
 if shared==null:return false
 shared.offer(domain,work,dt,urgent,began)
 return true

func offer(domain:StringName,work:Callable,dt:float,urgent:bool=false,began:int=0)->void:
 if began==0:began=Time.get_ticks_usec()
 var now:=Engine.get_process_frames()
 if registering_frame!=now:
  registering_frame=now
  registration_us=0
 if not slots.has(domain):
  slots[domain]={"work":work,"frame":-1,"last_turn":now-1,"queued_since":now,"delta":0.0,"owed":false,"urgent":false,"calls":0,"offers":0,"deferred_frames":0,"wait_frames_max":0,"callback_us":0,"callback_max_us":0,"callback_over_slice":0}
 var slot:Dictionary=slots[domain]
 if slot.frame!=now:
  slot.delta+=dt
  slot.offers+=1
 if not slot.owed:slot.queued_since=now
 slot.frame=now
 slot.owed=true
 slot.urgent=urgent
 registration_us+=Time.get_ticks_usec()-began

## An indivisible scene/physics/driver call can pass a deadline. Record its
## measured wall time on the active domain, independently of callback totals.
static func record_unit(kind:StringName,start_usec:int)->void:
 if measuring==null:return
 measuring.record_timed_unit(kind,Time.get_ticks_usec()-start_usec)

func record_timed_unit(kind:StringName,time_us:int)->void:
 var key:=str(current_domain)+"/"+str(kind)
 if not units.has(key):units[key]={"calls":0,"max_us":0,"over_1800us":0}
 var row:Dictionary=units[key]
 row.calls+=1
 row.max_us=maxi(row.max_us,time_us)
 if time_us>FRAME_US:row.over_1800us+=1

func _process(_dt:float)->void:
 var pending:Array[StringName]=[]
 var frame:=Engine.get_process_frames()
 var start:=Time.get_ticks_usec()
 for key:StringName in slots:
  var slot:Dictionary=slots[key]
  if slot.frame!=frame:
   slot.owed=false
   slot.delta=0.
  elif slot.owed and slot.work.is_valid():pending.append(key)
 if pending.is_empty():return
 var end:=start+FRAME_US-registration_us
 # Oldest serviced turn first. Equal-age domains that consumed less total
 # main-thread time go first. A missing local collision tile has first claim.
 pending.sort_custom(func(a:StringName,b:StringName)->bool:
  var first:Dictionary=slots[a]
  var second:Dictionary=slots[b]
  if first.urgent!=second.urgent:return first.urgent
  if first.last_turn!=second.last_turn:return first.last_turn<second.last_turn
  if first.callback_us!=second.callback_us:return first.callback_us<second.callback_us
  return a<b)
 var count:=pending.size()
 for index in count:
  var key:=pending[index]
  var slot:Dictionary=slots[key]
  var now:=Time.get_ticks_usec()
  if now+MIN_START_US>end:
   slot.deferred_frames+=1
   continue
  var remaining:=end-now
  var fair_share:=maxi(MIN_START_US,remaining/(count-index))
  if slot.urgent:fair_share=mini(remaining,maxi(fair_share,650))
  var slice_end:=mini(end,now+fair_share)
  var elapsed:float=slot.delta
  slot.owed=false
  slot.delta=0.
  slot.calls+=1
  slot.wait_frames_max=maxi(slot.wait_frames_max,frame-int(slot.queued_since))
  slot.last_turn=frame
  if index==0 and slot.urgent:collision_first_frames+=1
  measuring=self
  current_domain=key
  slot.work.call(elapsed,slice_end)
  measuring=null
  var cost:=Time.get_ticks_usec()-now
  slot.callback_us+=cost
  slot.callback_max_us=maxi(slot.callback_max_us,cost)
  if now+cost>slice_end:slot.callback_over_slice+=1
 last_us=registration_us+Time.get_ticks_usec()-start
 total_registration_us+=registration_us
 total_us+=last_us
 frames+=1
 maximum_us=maxi(maximum_us,last_us)
 if last_us>FRAME_US:
  overrun_frames+=1
  total_overrun_us+=last_us-FRAME_US
 samples[sample_cursor]=last_us
 sample_cursor=(sample_cursor+1)%SAMPLE_COUNT

func snapshot()->Dictionary:
 var services:Dictionary={}
 for key:StringName in slots:
  var s:Dictionary=slots[key]
  services[key]={"calls":s.calls,"offers":s.offers,"deferred_frames":s.deferred_frames,"max_wait_frames":s.wait_frames_max,"main_us":s.callback_us,"max_callback_us":s.callback_max_us,"slice_overruns":s.callback_over_slice}
 var window:=samples.slice(0,mini(frames,SAMPLE_COUNT))
 window.sort()
 return {"budget_us":FRAME_US,"sampled_frames":frames,"last_us":last_us,"peak_us":maximum_us,"total_us":total_us,"registration_us":total_registration_us,"overrun_frames":overrun_frames,"total_overrun_us":total_overrun_us,"p95_us_last_512":window[ceili(window.size()*.95)-1] if not window.is_empty() else 0,"p99_us_last_512":window[ceili(window.size()*.99)-1] if not window.is_empty() else 0,"collision_first_frames":collision_first_frames,"domains":services,"native_units":units.duplicate(true)}
