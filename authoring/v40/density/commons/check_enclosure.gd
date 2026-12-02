extends SceneTree
## Compare actual post-build retaining-wall collision shapes against pedestrian and logistics trajectories.
const DIR:="res://assets/v40/density/commons/cb1/"
var space:PhysicsDirectSpaceState3D
var probe:=PhysicsShapeQueryParameters3D.new()
var rows:Array=[]
var output_path:String
func _initialize()->void:run.call_deferred()
func vec(a:Array)->Vector3:return Vector3(a[0],a[1],a[2])
func trial(id:String,points:Array,radius:=.32)->void:
    if points.is_empty():return
    var c:=CapsuleShape3D.new();c.radius=radius;c.height=maxf(1.72,radius*2.+.03);probe.shape=c
    var lobby:=Vector3.UP*(c.height*.5+.04);var hits:=[]
    for j in points.size():
        var p:Vector3=vec(points[j])+lobby
        var m:Vector3=Vector3.ZERO if j+1==points.size() else vec(points[j+1])+lobby-p
        probe.transform=Transform3D(Basis.IDENTITY,p);probe.motion=Vector3.ZERO
        if not space.intersect_shape(probe,1).is_empty():hits.append(j);continue
        if m.length_squared()>.000001:
            probe.motion=m
            if space.cast_motion(probe)[0]<.99999:hits.append(j)
    rows.append({"route":id,"sweeps":points.size(),"new_wall_intersection":hits})
func run()->void:
    var arg:=OS.get_cmdline_user_args()
    output_path=arg[0];var geometry:=Node3D.new();root.add_child(geometry)
    var idx:Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/v40/density/commons/index.json"))
    var installed:=0
    for r:Dictionary in idx:
        if not str(r.path).begins_with(DIR):continue
        var cell:=load(r.path).instantiate() as Node3D
        for n in cell.get_children():
            if n is MeshInstance3D:cell.remove_child(n);n.free()
            elif n is StaticBody3D:n.collision_layer=8
        geometry.add_child(cell);installed+=1
    if installed<1:quit(3);return
    space=geometry.get_world_3d().direct_space_state
    probe.collision_mask=8
    for i in 4:await physics_frame
    for file in ["physical-routes-v11","v13/public-access-routes","v13/basement-retail-routes","v30/main-routes"]:
        var records:Array=JSON.parse_string(FileAccess.get_file_as_string("res://source/"+file+".json"))
        for r:Dictionary in records:
            if r.points.is_empty():continue
            var p:=vec(r.points[0])
            if p.z> -165. or p.y< -6. or p.y> -5.:continue
            trial(r.id,r.points)
    var database:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://source/gameplay/identity-sites.json"))
    var group:Dictionary=database.areas["C-B1"]
    for j in group.count:
        var a:Array=database.records[int(group.start)+j]
        trial("C-B1-identity-%d"%j,[[a[0],a[1],a[2]],[a[0]+a[3],a[1],a[2]+a[4]]])
    var a:Array=JSON.parse_string(FileAccess.get_file_as_string(arg[1]))
    trial("staff loading-yard to core",a,.43)
    var total:=0;var failures:=[]
    for row:Dictionary in rows:
        total+=row.sweeps
        if not row.new_wall_intersection.is_empty():failures.append(row)
    var file:=FileAccess.open(output_path,FileAccess.WRITE);file.store_string(JSON.stringify({"sectors":installed,"routes":rows.size(),"physical_sweeps":total,"failure_count":failures.size(),"failures":failures,"records":rows}," "));file.close()
    print("C_B1_ENVELOPE_SWEEPS ",rows.size()," / ",total,"; intersections ",failures)
    geometry.queue_free();await process_frame;quit()
