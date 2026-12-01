extends Node
const Reads = preload("res://resource_queue_v40.gd")
func _process(_delta:float)->void:
 Reads.drain_abandoned()
func _exit_tree()->void:
 Reads.drain_abandoned(10000)
