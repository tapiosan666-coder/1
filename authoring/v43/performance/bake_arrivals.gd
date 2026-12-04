extends "res://authoring/v40/stream/bake_arrivals.gd"

## Bake the same final movement/roof apertures selected by the walking stream.
## The v40 authoring order predated these override layers.
func output_folder()->String:return "res://assets/v43/stream/arrivals/"
func output_registry()->String:return "res://source/v43_stream/arrivals.json"
func apply_overrides(stream)->void:
 stream.movement_cells=json("res://assets/v40/stream/es_cells/index.json")
 stream.corrected_roof_cells=json("res://assets/v41/roof-rest/cells.json")
