extends MeshInstance3D
## Gravity pendulum with an effective length of 1.24 m. Phase survives district unloads.
func _process(_dt: float) -> void:
 rotation.z=.145*sin(Time.get_ticks_msec()*.001*sqrt(9.81/1.24))
