extends RefCounted
## Compact distributions for ordinary play. Raw microsecond intervals stay in frames.jsonl.
## Exact for intervals <100 ms; coarser bins bound memory on arbitrarily long sessions.
var phases:Dictionary
var last_write:int
func add(rows:Array)->void:
 for row:Dictionary in rows:
  if not row.has("frame_intervals_us"):continue
  var phase:String=row.get("phase","unknown")
  if not phases.has(phase):phases[phase]={"n":0,"sum":0,"max":0,"over100":0,"counts":{},"sums":{}}
  var a:Dictionary=phases[phase]
  for dt:int in row.frame_intervals_us:
   var width:=1 if dt<=100000 else (250 if dt<=1_000_000 else (5000 if dt<=10_000_000 else 1000000))
   var upper:int=((dt+width-1)/width)*width
   a.counts[upper]=int(a.counts.get(upper,0))+1
   a.sums[upper]=int(a.sums.get(upper,0))+dt
   a.n+=1;a.sum+=dt;a.max=maxi(a.max,dt)
   if dt>100000:a.over100+=1
func summary(a:Dictionary)->Dictionary:
 var result:={"frames":a.n,"interval_mean_ms":float(a.sum)/a.n/1000.,"max_ms":a.max*.001,"frames_over_100_ms":a.over100}
 var keys:Array=a.counts.keys();keys.sort()
 var total:=0
 for k:int in keys:
  total+=int(a.counts[k])
  if total>=ceili(.95*a.n) and not result.has("p95_ms"):result.p95_ms=k*.001
  if total>=ceili(.99*a.n):
   result.p99_ms=k*.001
   break
 keys.reverse()
 for percent:float in [.01,.001]:
  var req:=maxi(1,ceili(percent*a.n))
  var rem:=req
  var tail_sum:=0.
  for k:int in keys:
   var c:int=a.counts[k]
   var use:=mini(rem,c)
   tail_sum+=float(a.sums[k])*use/c
   rem-=use
   if rem==0:break
  result["low_1pct_fps" if percent==.01 else "low_0_1pct_fps"]=req*1000000./maxf(1.,tail_sum)
 return result
func save(folder:String,force:bool=false)->void:
 if not force and Time.get_ticks_msec()-last_write<15000:return
 var output:={"units":"wall-clock process-frame intervals, including vsync; low FPS = 1 / mean of slowest ceil(N*f) frames","precision":"histogram upper bound: 1 us up to 100 ms, then 0.25 ms up to 1 s, 5 ms up to 10 s, 1 s above; actual maximum and sums retained; partial boundary bin tail uses its mean. Exact raw intervals are in frames.jsonl.","phases":{}}
 for phase:String in phases:
  if phases[phase].n:output.phases[phase]=summary(phases[phase])
 if output.phases.is_empty():return
 var f:=FileAccess.open(folder.path_join("summary.json"),FileAccess.WRITE)
 if f:f.store_string(JSON.stringify(output," "));f.close();last_write=Time.get_ticks_msec()
