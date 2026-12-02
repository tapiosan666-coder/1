extends Node3D
## This is the clock in the building, visible from both sides of the opening.
var elapsed:=1.0
func _process(delta:float)->void:
 elapsed+=delta
 if elapsed<1.:return
 elapsed=fmod(elapsed,1.)
 var t:=Time.get_time_dict_from_system()
 var m:float=t.minute+t.second/60.
 var h:float=(int(t.hour)%12)+m/60.
 for face in get_children():
  face.get_node("Hour").rotation.z=-TAU*h/12.
  face.get_node("Minute").rotation.z=-TAU*m/60.
