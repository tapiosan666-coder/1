extends SceneTree

func _initialize():call_deferred("run")
func run():
 var rig=load("res://escalator_v2.gd").new()
 root.add_child(rig)
 var palette:Dictionary=load("res://assets/v36/runtime-palette.tres").get_meta("materials")
 rig.setup({"escalators":[]},palette)
 var manifest:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/v30/world/context.json")).manifest
 for d:Dictionary in manifest.escalators:rig.machine_resources(d.rise_m,d.run_m)
 var lib=Resource.new()
 lib.set_meta("machines",rig.shared_machines)
 lib.set_meta("tread",rig.shared_tread)
 lib.set_meta("exit_symbol",rig.no_entry_symbol())
 var err:=ResourceSaver.save(lib,"res://assets/v40/stream/es_machines.res",ResourceSaver.FLAG_COMPRESS)
 print("V40_ES_LIBRARY ",rig.shared_machines.size()," unique rise/run geometries for ",manifest.escalators.size()," banks; save ",err)
 quit(err)
