extends "res://authoring/v44/life/connector_survey.gd"
## Add the pre-existing C southeast basement interior and shop fixtures to
## the real world/guards/new facade solids already loaded by connector_survey.
func run()->void:
	world=root.world_3d
	var sales:Dictionary=js("res://assets/v40retail/sales/manifest.json").stores
	for id:String in ["CB1-CSE-1","CB1-CSE-2","CB1-CSE-3","CB1-CSE-4"]:
		if not sales.has(id):continue
		for i in int(sales[id].parts):install("res://assets/v40retail/sales/%s-%02d.scn"%[id,i])
	for i in range(-1,4):
		for j in range(-8,-4):
			for rev:String in ["v37","v38"]:install("res://assets/%s/districts/B1_%d_%d.scn"%[rev,i,j])
	await super.run()
