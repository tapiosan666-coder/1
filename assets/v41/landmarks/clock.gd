extends Node3D
## This is the clock in the building, visible from both sides of the opening.
var elapsed:=1.0
func _process(delta:float)->void:
 elapsed+=delta
 if elapsed<1.:return
 elapsed=fmod(elapsed,1.)
 var day:=get_tree().get_first_node_in_group("mall_day_clock")
 var m:float
 var h:float
 if day!=null:
  m=float(day.minute_of_day%60)+float(day.second_of_minute)/60.
  h=fmod(float(day.hour_value),12.)
 else:
  var t:=Time.get_time_dict_from_system()
  m=t.minute+t.second/60.
  h=(int(t.hour)%12)+m/60.
 for face in get_children():
  face.get_node("Hour").rotation.z=-TAU*h/12.
  face.get_node("Minute").rotation.z=-TAU*m/60.
