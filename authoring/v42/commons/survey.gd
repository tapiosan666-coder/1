extends SceneTree
## Qualify the entire occupied envelope and a standing apron on the normal release collisions.
var game: Node
var stage: Node
var physics: Node
var space: PhysicsDirectSpaceState3D
var exceptions: Array[RID] = []
var box_shape := BoxShape3D.new()
var query := PhysicsShapeQueryParameters3D.new()
var installed := {}
var fixture_paths := {}
var accepted := []
var failures := {}
func _initialize() -> void:
    run.call_deferred()
func strip_visuals(node: Node) -> void:
    for child in node.get_children():
        if child is MeshInstance3D or child is MultiMeshInstance3D or child is Light3D:
            node.remove_child(child)
            child.free()
        else:
            strip_visuals(child)
func install(path: String) -> void:
    if installed.has(path): return
    installed[path] = true
    var packed := load(path) as PackedScene
    if packed == null: return
    var node := packed.instantiate()
    for scripted:Node in node.find_children("*","",true,false):
        if scripted.get_script()!=null and scripted.get_script().resource_path.get_file() in ["clock.gd","movement.gd"]:scripted.set_script(null)
    strip_visuals(node)
    stage.add_child(node)
func empty(p:Vector3, a:Basis, size:Vector3) -> bool:
    box_shape.size = size
    query.transform = Transform3D(a,p)
    return space.intersect_shape(query,1).is_empty()
func ground(p:Vector3) -> float:
    var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.65,p-Vector3.UP*.21,1,exceptions))
    if hit.is_empty() or hit.normal.y < .982 or absf(hit.position.y-p.y)>.15:return INF
    return hit.position.y
func record(row:Dictionary) -> String:
    var p:=Vector3(row.x,row.y,row.z)
    var a:=Basis(Vector3.UP,row.yaw)
    var heights:Array[float]=[]
    for u:float in [-.49,0.,.49]:
        for v:float in [-.48,0.,.48]:
            var sy:=ground(p+a*Vector3(u*float(row.w),0,v*float(row.d)))
            if is_inf(sy):return "support"
            heights.append(sy)
    if heights.max()-heights.min()>.043: return "tilt"
    p.y=heights.max()
    var front:Vector3=p+a*Vector3(0,0,row.d*.5+1.03)
    for du:float in [-.4,0.,.4]:
        if is_inf(ground(front+a*Vector3(du*float(row.w),0,0))):return "apron floor"
    if not empty(p+Vector3.UP*(row.h*.5+.08),a,Vector3(row.w+.16,row.h,row.d+.17)):return "occupied"
    if not empty(front+Vector3.UP*1.01,a,Vector3(row.w-.18,1.85,1.79)):return "apron obstructed"
    var stand := front + a*Vector3(0,0,1.04)
    row["ground"]=snappedf(p.y,.001)
    row["stand"]=[snappedf(stand.x,.001),snappedf(stand.y,.001),snappedf(stand.z,.001)]
    accepted.append(row)
    return "pass"
func run() -> void:
    var args:=OS.get_cmdline_user_args()
    var rows:Array=JSON.parse_string(FileAccess.get_file_as_string(args[0]))
    RenderingServer.set_render_loop_enabled(false)
    game=load("res://main.tscn").instantiate();game.mode="commons_survey";root.add_child(game)
    while game.results.is_empty():await process_frame
    game.shoppers_v18.set_enabled(false,true)
    game.player.set_physics_process(false)
    physics=game.get_node("V30_Runtime");physics.stream_ready=false
    stage=Node3D.new();game.add_child(stage)
    exceptions=[game.player.get_rid()]
    query.shape=box_shape;query.collision_mask=1;query.exclude=exceptions
    space=game.player.get_world_3d().direct_space_state
    var locations:Dictionary={}
    for r:Dictionary in rows:
        var p=Vector3(r.x,r.y,r.z)
        for z:Dictionary in physics.needed_zones(p):
            if z.tier=="physics":locations[physics.scene_path(z)]=true
        var cx:=floori(p.x/32.);var cz:=floori(p.z/32.)
        for xx in range(cx-1,cx+2):
            for zz in range(cz-1,cz+2):
                var path:="res://assets/v38/districts/%s_%d_%d.scn" % [r.floor,xx,zz]
                if ResourceLoader.exists(path):locations[path]=true
    # Load v40 and v41 installed display bodies as well as the native shell.
    var indexes := ["res://assets/v40/density/cells.json","res://assets/v41/landmarks/index.json","res://assets/v41/frontages/index.json","res://assets/v41/roof-rest/index.json"]
    for catalog:String in indexes:
        for entry:Array in JSON.parse_string(FileAccess.get_file_as_string(catalog)):
            locations[entry[0]]=true
    for path:String in locations:install(path)
    for frames in 4:await physics_frame
    for row:Dictionary in rows:
        var result:=record(row)
        failures[result]=failures.get(result,0)+1
    var handle:=FileAccess.open(args[1],FileAccess.WRITE)
    handle.store_string(JSON.stringify({"sites":accepted,"tests":failures,"loaded_sectors":installed.size()}))
    print("COMMONS_SITE_SURVEY ",failures," sectors ",installed.size())
    game.queue_free();await process_frame;quit()
