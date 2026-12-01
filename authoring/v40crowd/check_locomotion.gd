extends "res://authoring/v40crowd/bench_crowd.gd"
## Exercise pause/hold and release against the same MultiMesh slots used for scanning.
class ToolHunt extends Hunt:
 var target:=4124
 func nearby(_at:Vector3,_radius:float)->Array:return [target]
 func clear_sight(_a:Vector3,_b:Vector3)->bool:return true

func capture()->void:
 var hall:=Hall.new()
 root.add_child(hall);hall.add_child(hall.player);hall.player.add_child(hall.player.camera)
 var mode:=ToolHunt.new();mode.game=hall;mode.run=load("res://gameplay_v39_rules.gd").new(5000,361)
 var crowd=load("res://gameplay_v39_crowd.gd").new()
 hall.add_child(crowd);crowd.setup(mode,hall.read_json("res://source/gameplay/identity-sites.json"));crowd.set_process(false)
 var id:=mode.target
 var center:Vector3=crowd.homes[id]+crowd.tracks[id]*.45
 hall.player.position=center+Vector3(0.,1.,9.)
 hall.player.reset_physics_interpolation();hall.player.force_update_transform();hall.player.camera.force_update_transform()
 crowd.near_ids.assign([id]);crowd.render_near(hall.player.position)
 var passed:={"normal_visible":crowd.previous[0].has(id),"normal_gpu_lane":crowd.visible_ids.is_empty()}
 crowd.attract(center,8.);crowd.clock=4.;crowd.render_near(hall.player.position)
 passed["hold_position"]=crowd.position_of(id).distance_to(center)<.0001
 var held_pose:=crowd.batches[0].get_instance_custom_data(0) as Color
 passed["hold_uses_idle"]=is_equal_approx(fmod(held_pose.g,4.),0.) and is_equal_approx(held_pose.a,1.)
 passed["held_mesh_at_target"]=crowd.batches[0].get_instance_transform(0).origin.distance_to(center)<.0005
 var normal_phase:float=crowd.lane_at(id,8.1).x
 crowd.clock=8.1;crowd._process(0.)
 passed["release_same_lane"]=crowd.position_of(id).distance_to(crowd.homes[id]+crowd.tracks[id]*normal_phase)<.0001
 var release_slot:int=crowd.previous[0].find(id)
 passed["release_gpu_resumed"]=release_slot>=0 and crowd.attracted.is_empty() and crowd.visible_ids.is_empty() and crowd.batches[0].get_instance_custom_data(release_slot).a==0.
 var out:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
 out.store_string(JSON.stringify({"id":id,"checks":passed,"pass":not passed.values().has(false)}," "));out.close()
 print(passed)
 hall.free();quit(int(passed.values().has(false)))
