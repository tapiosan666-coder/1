extends Node3D
## One timer belongs to the streamed clock display, shared by both readable faces.
@onready var faces := [$DialFront, $DialBack]

func _ready() -> void:
 update_hands()
 var timer := Timer.new()
 timer.wait_time = 1.0
 add_child(timer)
 timer.timeout.connect(update_hands)
 timer.start()

func update_hands() -> void:
 var time := Time.get_time_dict_from_system()
 var sec:float = time.second
 var minute:float = time.minute + sec / 60.0
 var hour:float = fmod(time.hour, 12.0) + minute / 60.0
 for face:Node3D in faces:
  face.get_node("Hour").rotation.z = -TAU * hour / 12.0
  face.get_node("Minute").rotation.z = -TAU * minute / 60.0
  face.get_node("Second").rotation.z = -TAU * sec / 60.0
