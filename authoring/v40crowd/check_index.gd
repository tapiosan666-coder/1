extends "res://authoring/v40crowd/bench_crowd.gd"
## Validate the optimized selection against all 5,000 IDs without spatial pruning.
func baseline_position(row:Array,id:int,seconds:float)->Vector3:
 var base:=Vector3(row[0],row[1],row[2]);var lane:=Vector3(row[3],0.,row[4])
 var length:=lane.length()
 if length<.01:return base
 var travel:=length/(.86+float(id%9)*.035);var pause:=1.4+float(id%6)*.42
 var t:=fposmod(seconds+float(id%103)*.431,2.*(travel+pause))
 var x:=0.
 if t<travel:x=t/travel
 elif t<travel+pause:x=1.
 elif t<2.*travel+pause:x=1.-(t-travel-pause)/travel
 return base+lane*x
func capture()->void:
 var hall:=Hall.new();root.add_child(hall);hall.add_child(hall.player);hall.player.add_child(hall.player.camera);hall.player.camera.position.y=1.65;hall.player.camera.current=true
 var mode:=Hunt.new();mode.game=hall;mode.run=load("res://gameplay_v39_rules.gd").new(5000,361)
 var crowd=load("res://gameplay_v39_crowd.gd").new();hall.add_child(crowd)
 var data:Dictionary=hall.read_json("res://source/gameplay/identity-sites.json")
 crowd.setup(mode,data);crowd.set_process(false)
 var worst:=0.;var comparisons:=0;var missing_scan:=0;var missing_draw:=0;var scan_queries:=0;var draw_queries:=0
 var max_batches:=0
 for t:float in [0.,.34,7.,1932.125,99999.625]:
  crowd.clock=t
  for id in 5000:
   worst=maxf(worst,crowd.position_of(id).distance_to(baseline_position(data.records[id],id,t)))
   comparisons+=1
  for floor_name:String in data.areas:
   var area:Dictionary=data.areas[floor_name]
   var eye:Vector3=crowd.position_of(area.start+floori(area.count*.5))+Vector3.UP*1.65
   hall.player.position=eye-Vector3.UP*1.65;hall.player.rotation.y=fposmod(t,TAU)
   hall.player.force_update_transform();hall.player.camera.force_update_transform()
   var camera:Camera3D=hall.player.camera
   var ids:Array[int]=crowd.seek_area(eye,6.)
   var scan:Dictionary={};for id:int in ids:scan[id]=true
   crowd.refresh_visibility(hall.player.position,camera);crowd.render_near(hall.player.position)
   var drawn:Dictionary={}
   for group:int in [0,1,4]:
    for id:int in crowd.previous[group]:drawn[id]=true
   max_batches=maxi(max_batches,drawn.size())
   for id in 5000:
    var pos:Vector3=crowd.position_of(id)
    if eye.distance_to(pos)<=6.:
     scan_queries+=1
     if not scan.has(id):missing_scan+=1
    if hall.player.position.distance_squared_to(pos)>62.*62. or absf(pos.y-hall.player.position.y)>11.5:continue
    if not camera.is_position_in_frustum(pos+Vector3.UP) and not camera.is_position_in_frustum(pos+Vector3.UP*1.8):continue
    draw_queries+=1
    if not drawn.has(id):missing_draw+=1
 var result:={"position_checks":comparisons,"max_position_delta_m":worst,"scan_proximity_eligible":scan_queries,"scan_proximity_omitted":missing_scan,"reference_frustum_person_samples":draw_queries,"reference_frustum_person_samples_omitted":missing_draw,"poses_per_floor":5,"floors":15,"max_visible_bodies":max_batches,"pass":worst<.001 and missing_scan==0 and missing_draw==0,"scope":"Native in-engine replay against v39 lane equations, brute-force scanner-distance and camera visibility predicates, all 15 floor samples. Does not independently re-walk 5,000 sites."}
 var f:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);f.store_string(JSON.stringify(result," "));f.close();print(result);hall.free();quit(0 if result["pass"] else 1)
