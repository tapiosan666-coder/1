extends SceneTree
## Inspect the finished native kits, including the board and fruit tables used by older floor plans.
## Identify the load-bearing millwork by its actual geometry and input surfaces.
const BASE:="res://assets/v40retail/sales/shared/"
func _initialize():
	var result:Dictionary={}
	for name_ in DirAccess.get_files_at(BASE):
		if not name_.begins_with("mesh-") or not name_.ends_with(".res"):continue
		var m:=load(BASE+name_) as Mesh
		var titles:Array=[];var preserve:Array=[]
		for i in m.get_surface_count():
			var mat:=m.surface_get_material(i);titles.append(mat.resource_name)
		var book:=titles.has("v32 satin brass end frames") and titles.has("Paper_page_edges")
		var crates:=titles.has("V14_original_price_labels") and titles.has("V14_food_colour_0")
		var island:=titles.has("V29_ivory_lacquer") and titles.has("FY21_tomato.006") and titles.has("Laminated_pastry.007")
		if not (book or crates or island):continue
		var bb:=m.get_aabb()
		if book and (bb.size.x>1.83 or bb.size.x<1.77):continue
		if crates and (bb.size.x>2.20 or bb.size.x<2.05 or not titles.has("CC0_Smoked_walnut")):continue
		if island and (bb.size.x>1.84 or bb.size.x<1.73):continue
		for i in titles.size():
			var s:String=titles[i]
			if s in ["v32 CC0 oak veneer","v32 satin brass end frames","Anodised_graphite","CC0_Oak_veneer","CC0_Smoked_walnut"] or s.begins_with("V29_") or s=="V14_original_price_labels":preserve.append(i)
		var faces:Array=[]
		for si:int in preserve:
			if not titles[si] in ["v32 CC0 oak veneer","CC0_Oak_veneer","CC0_Smoked_walnut"]:continue
			var arr:=m.surface_get_arrays(si)
			var points:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
			var ids:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
			for j in range(0,ids.size(),3):
				var a:=points[ids[j]];var b:=points[ids[j+1]];var c:=points[ids[j+2]]
				if absf(a.y-b.y)>.004 or absf(a.y-c.y)>.004 or a.y<.115:continue
				if (c-a).cross(b-a).y<.00005:continue
				faces.append([a.x,a.z,b.x,b.z,c.x,c.z,a.y])
		result[name_.get_basename()]={"kind":"book" if book else ("crates" if crates else "island"),"keep":preserve,"faces":faces,"materials":titles}
	var out:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);out.store_string(JSON.stringify(result));out.close()
	print("MATCHED NATIVE SHOP KITS ",result.size());quit()
