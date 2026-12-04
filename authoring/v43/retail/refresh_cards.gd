extends "res://authoring/v43/retail/bake.gd"
func _initialize()->void:
	scratch=OS.get_cmdline_user_args()[0]
	var sheet:=texture("collections")
	quit(0 if sheet else 1)
