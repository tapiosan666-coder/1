extends Node3D
## Visible 18-, 13- and 11-tooth demo train operates during the atrium's five-minute chime.
var day:Node
var last_second:=-1
var fractional:=0.0
var last_reading:=-1.0

func _ready()->void:
 day=get_tree().get_first_node_in_group("mall_day_clock")
 if not day:set_process(false);return
 _process(0.0)

func _process(delta:float)->void:
 var sec:=int(day.second_of_minute)
 if sec!=last_second:
  last_second=sec;fractional=0.0
 else:fractional=minf(.98,fractional+delta)
 var minute:=int(day.minute_of_day)
 var t:=float(sec)+fractional
 var reading:=float(minute)*60.0+t
 if absf(reading-last_reading)<.033:return
 last_reading=reading
 show_reading(minute,t)

func show_reading(minute:int,seconds:float)->void:
 var m:=float(minute%60)+seconds/60.
 $Hour.rotation.z=-TAU*(float(minute)/60.+seconds/3600.)/12.
 $Minute.rotation.z=-TAU*m/60.
 var p:=clampf((float(minute%5)*60.+seconds)/6.4,0.,1.)
 var integrated:=float(floori(minute/5.0))+p*p*(3.-2.*p)
 var angle:=TAU*integrated
 $gear_18.rotation.z=-angle
 $gear_13.rotation.z=angle*18./13.+PI/13.
 $gear_11.rotation.z=-angle*18./11.+PI/11.
