extends "res://authoring/v42/retail/survey.gd"
## Use the actual v43 culling manifest and built resort scenes. Collider tags are
## normalized only when matching an island from the old or the new district.
func json_data(path:String):
	if path=="res://assets/v42/retail/index.json":
		return super.json_data("res://assets/v43/retail/index.json")
	if path=="res://assets/v42/gardens/index.json":
		var gardens:Array=super.json_data(path)
		if FileAccess.file_exists("res://assets/v43/resort/index.json"):
			gardens.append_array(super.json_data("res://assets/v43/resort/index.json"))
		return gardens
	return super.json_data(path)

func stop_on_fixture(p:Array,expected:String)->Dictionary:
	if expected.begins_with("refit-"):
		return super.stop_on_fixture(p,expected)
	var result:Dictionary=super.stop_on_fixture(p,"res://assets/v42/retail/")
	if not result.contact:
		return super.stop_on_fixture(p,"res://assets/v43/retail/cells/")
	return result
