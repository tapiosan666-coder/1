extends SceneTree
const DEST:="res://assets/v40/public/"
var rows:Array=[]
class Survey:
	extends Node3D
	var player:Node3D
	func read_json(path:String)->Variant:return JSON.parse_string(FileAccess.get_file_as_string(path))
func assign(n:Node,base:Node)->void:
	for child in n.get_children():
		child.owner=base
		if child.scene_file_path.is_empty():assign(child,base)
func tally(n:Node)->Dictionary:
	var out:Dictionary={}
	for child in n.find_children("*","",true,false):
		var key:String=child.get_class()
		out[key]=int(out.get(key,0))+1
		if child is MultiMeshInstance3D:out["instances"]=int(out.get("instances",0))+child.multimesh.instance_count
	return out
func save(id:String,n:Node3D)->void:
	assign(n,n)
	var file:=DEST+id+".scn"
	var scene:=PackedScene.new()
	if scene.pack(n)!=OK or ResourceSaver.save(scene,file,ResourceSaver.FLAG_COMPRESS)!=OK:
		quit(2);return
	var saved:PackedScene=load(file)
	var check:Node=saved.instantiate()
	if tally(check)!=tally(n):push_error("Community scene census differs: "+id);quit(3);return
	rows.append([id,tally(n)])
	check.free()
	n.free()
func _initialize()->void:call_deferred("run")
func run()->void:
	if RenderingServer.get_video_adapter_name().is_empty():quit(4);return
	var mock:=Survey.new()
	mock.player=Node3D.new();mock.player.position=Vector3(1e5,1e5,1e5);mock.add_child(mock.player);root.add_child(mock)
	var courts:=preload("res://commons_v36.gd").new()
	var decks:=preload("res://parking_v36.gd").new()
	var landscape:=preload("res://greenbelt_v38.gd").new()
	mock.add_child(courts);mock.add_child(decks)
	courts.setup(mock);decks.setup(mock)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST))
	for site in courts.zones:save(site.zone,courts.build(site))
	for site in decks.sites:save("parking-"+site.floor,decks.build_deck(site))
	landscape.setup(mock.read_json("res://source/v38/greenbelt.json"))
	landscape.set_script(null)
	save("greenbelt",landscape)
	var f:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	f.store_string(JSON.stringify(rows));f.close()
	print("PUBLIC_BAKE ",rows.size())
	mock.free();quit()
