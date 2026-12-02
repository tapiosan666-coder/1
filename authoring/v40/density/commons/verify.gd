extends "res://authoring/v40/density/commons/survey.gd"
## Replay the production public collision cells plus new physical fixtures (including roofs).
var inspector:CharacterBody3D
func verify_site(r:Dictionary)->Dictionary:
    var axis:=Basis(Vector3.UP,float(r.yaw))
    var o:=Vector3(r.x,r.ground,r.z)
    var front:Vector3=o+axis*Vector3(0.,.889,r.d*.5+1.02)
    inspector.global_position=front+axis*Vector3(-r.w*.43,0.,0.)
    inspector.force_update_transform()
    var legs:=[axis*Vector3(r.w*.43,0.,0.),axis*Vector3(0.,0.,-.42),axis*Vector3(0.,0.,.42),axis*Vector3(r.w*.43,0.,0.)]
    var floor_ok:=true;var blocked:=[]
    for leg:Vector3 in legs:
        for i in 8:
            var result:=inspector.move_and_collide(leg/8.,false,.002)
            if result:
                blocked.append(str(result.get_collider().name))
                break
            var support:=ground(inspector.global_position-Vector3.UP*.889)
            floor_ok=floor_ok and not is_inf(support)
    var scene_path:="res://assets/v40/density/commons/zones/"+str(r.id)+".scn"
    var root_node:=load(scene_path).instantiate() as Node3D
    var vb:=AABB();var meshes:=0;var native_scans:=0
    for n in root_node.get_children():
        if n is GeometryInstance3D:
            var transform:Transform3D=Transform3D(axis,o).affine_inverse()*n.transform
            var b:AABB=transform*n.get_aabb()
            if meshes==0:vb=b
            else:vb=vb.merge(b)
            meshes+=1
            if n is MultiMeshInstance3D:
                if n.multimesh.instance_count>0 and n.multimesh.buffer.size()==n.multimesh.instance_count*12:
                    for mat in n.multimesh.instance_count:
                        if n.multimesh.get_instance_transform(mat).basis.determinant()>0.000001:native_scans+=1
            elif n.name not in [&"Joinery",&"MerchantEdition"]:native_scans+=1
    var inside:bool=vb.position.x > -r.w*.5-.09 and vb.end.x <r.w*.5+.09 and vb.position.z > -r.d*.5-.09 and vb.end.z <r.d*.5+.09 and vb.position.y>-.06 and vb.end.y<r.h+.07
    root_node.free()
    return {"id":r.id,"wing":r.wing,"floor":r.floor,"program":r.program,"merchant":r.merchant,"walk_clear":blocked.is_empty(),"walk_blockers":blocked,"supported_during_walk":floor_ok,"visuals_inside_surveyed_bay":inside,"geometry_nodes":meshes,"loaded_photographic_objects":native_scans,"bounds":[vb.position.x,vb.position.y,vb.position.z,vb.end.x,vb.end.y,vb.end.z]}
func run() -> void:
    var args:=OS.get_cmdline_user_args()
    var rows:Array=JSON.parse_string(FileAccess.get_file_as_string(args[0]))
    RenderingServer.set_render_loop_enabled(false)
    game=load("res://main.tscn").instantiate();game.mode="commons_verify";root.add_child(game)
    while game.results.is_empty():await process_frame
    game.shoppers_v18.set_enabled(false,true);game.player.set_physics_process(false)
    physics=game.get_node("V30_Runtime");physics.stream_ready=false
    stage=Node3D.new();game.add_child(stage)
    exceptions=[game.player.get_rid()]
    query.shape=box_shape;query.collision_mask=1;query.exclude=exceptions
    space=game.player.get_world_3d().direct_space_state
    for r:Dictionary in rows:
        for z:Dictionary in physics.needed_zones(Vector3(r.x,r.y,r.z)):
            if z.tier=="physics":install(physics.scene_path(z))
        var cx:=floori(r.x/32.);var cz:=floori(r.z/32.)
        for x in range(cx-1,cx+2):
            for z in range(cz-1,cz+2):
                var path:="res://assets/v38/districts/%s_%d_%d.scn" % [r.floor,x,z]
                if ResourceLoader.exists(path):install(path)
        install("res://assets/v40/density/commons/zones/"+str(r.id)+".scn")
    var density_index:Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/v40/density/commons/index.json"))
    for item:Dictionary in density_index:
        if str(item.path).begins_with("res://assets/v40/density/commons/cb1/"):install(item.path)
    inspector=CharacterBody3D.new();inspector.collision_layer=0;inspector.collision_mask=1
    var shape:=CapsuleShape3D.new();shape.radius=.32;shape.height=1.72
    var s:=CollisionShape3D.new();s.shape=shape;inspector.add_child(s);stage.add_child(inspector)
    for i in 4:await physics_frame
    for r:Dictionary in rows:accepted.append(verify_site(r))
    var handle:=FileAccess.open(args[1],FileAccess.WRITE);handle.store_string(JSON.stringify(accepted," "))
    print("COMMONS_NATIVE_WALK ",accepted.size()," using ",installed.size()," packed sectors and exhibits")
    game.queue_free();await process_frame;quit()
