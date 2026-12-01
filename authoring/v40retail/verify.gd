extends SceneTree

class RetailHost extends Node3D:
 var font:Font
 var player:Node3D
 func v3(row:Array)->Vector3:return Vector3(row[0],row[1],row[2])
 func read_json(path:String):return JSON.parse_string(FileAccess.get_file_as_string(path))
class Runtime extends Node:
 var definitions:Array=[]
 var active:Dictionary={}
 var sun_cover:Node
func _initialize()->void: call_deferred("check")
func rss()->int:
 var f:=FileAccess.open("/proc/self/status",FileAccess.READ)
 if f==null:return -1
 for _n in 200:
  var line:=f.get_line()
  if line.begins_with("VmRSS:"):return int(line.trim_prefix("VmRSS:").strip_edges().get_slice(" ",0))
  if f.eof_reached():break
 return -1
func check()->void:
 var args:=OS.get_cmdline_user_args()
 var out:=""
 for a:String in args:
  if a.begins_with("--out="):out=a.trim_prefix("--out=")
 var g:=RetailHost.new()
 var world:=Runtime.new()
 world.name="V30_Runtime"
 g.add_child(world)
 root.add_child(g)
 g.font=load("res://assets/NotoSansCJKjp-Regular.otf")
 g.player=Node3D.new()
 g.add_child(g.player)
 g.player.position=Vector3(0,1000,0)
 var use_native:=not args.has("--v39")
 var sales=load("res://sales_v40.gd" if use_native else "res://sales_v39.gd").new()
 g.add_child(sales)
 var begin:=Time.get_ticks_usec()
 sales.setup(g)
 var setup_usec:=Time.get_ticks_usec()-begin
 sales.set_process(false)
 var result:={"source":"v40" if use_native else "v39","setup_us":setup_usec,"backend":RenderingServer.get_video_adapter_name(),"points":{}}
 for id:String in ["A1F-051","B1-AE1","C1F-CNW-2"]:
  var store:Dictionary=sales.data.stores.filter(func(s):return s.id==id)[0]
  var point:Vector3=g.v3(store.entry)+Vector3.UP*.05
  var toward:Vector3=g.v3(store.placements[0].p)-point
  toward.y=0
  toward=toward.normalized()
  g.player.position=point
  var expected:Array=[]
  for s:Dictionary in sales.data.stores:
   if sales.arrival_store(point,toward,s):expected.append(s.id)
  var waiting:=true
  var peak:=0
  var work:=0
  var calls:=0
  begin=Time.get_ticks_usec()
  while waiting:
   var start:=Time.get_ticks_usec()
   waiting=not sales.prepare_arrival(point,toward,start+2700)
   var cost:=Time.get_ticks_usec()-start
   peak=maxi(peak,cost)
   work+=cost
   calls+=1
   if calls>10000 or Time.get_ticks_usec()-begin>120000000:
    push_error("stalled "+id);quit(3);return
   if waiting: await process_frame
  var elapsed_usec:=Time.get_ticks_usec()-begin
  var bodies:=0
  var renders:=0
  var instances:=0
  var labels:=0
  var missing:Array=[]
  for wanted:String in expected:
   if not sales.active.has(wanted):
    missing.append(wanted)
    continue
   var holder:Node=sales.active[wanted]
   bodies+=holder.find_children("*","StaticBody3D",true,false).size()
   labels+=holder.find_children("*","Label3D",true,false).size()
   for node:MultiMeshInstance3D in holder.find_children("*","MultiMeshInstance3D",true,false):
    renders+=1
    instances+=node.multimesh.instance_count
  result.points[id]={"required":expected.size(),"missing":missing,"wall_usec":elapsed_usec,"main_usec":work,"peak_callback_usec":peak,"callbacks":calls,"resident_kib":rss(),"colliders":bodies,"batches":renders,"instances":instances,"labels":labels}
  print("SALES_VERIFY ",id," ",result.points[id])
  for key in sales.active.keys():
   sales.active[key].free()
   sales.active.erase(key)
 var output:=FileAccess.open(out,FileAccess.WRITE)
 output.store_string(JSON.stringify(result," "))
 output.close()
 g.free()
 quit()
