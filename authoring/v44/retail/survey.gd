extends "res://authoring/v43/retail/survey.gd"
## v44 retains the existing fixtures' collision footprints. Include installed v44
## finishes and public architecture in the same per-floor physics space.
func json_data(path:String):
	var entries=super.json_data(path)
	if path=="res://assets/v42/gardens/index.json":
		for extra:String in ["res://assets/v44/retail/index.json","res://assets/v44/passages/index.json","res://assets/v44/stream/woodland/index.json"]:
			if FileAccess.file_exists(extra):entries.append_array(super.json_data(extra))
	return entries
