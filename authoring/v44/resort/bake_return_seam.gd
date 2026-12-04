extends "res://authoring/v44/resort/warp.gd"
## The original southwest exchange arcade has faces in the eastern neighbour's
## batch, even though every point in this altered shop return is west of x=-96.
func _initialize():call_deferred("seam")
func seam():
 setup_bays();var local:Array=[]
 for b:Dictionary in bays:
  if b.get("id")=="C1F-CSW-3":local.append(b)
 assert(local.size()==1)
 var original:Dictionary=FileAccess.open_compressed("res://assets/v43/stream/world-routes.dat",FileAccess.READ,FileAccess.COMPRESSION_ZSTD).get_var(false).paths
 var current:Dictionary=read_json("res://assets/v44/resort/shell-index.json")
 var updates:={}
 var ids:Array=original.keys();ids.sort()
 for id:String in ids:
  if not id.ends_with("_-2_-5") or id.get_slice("_",0) not in ["physics","shell","detail","interior"]:continue
  var src:String=current.get(id,original[id])
  if src.ends_with("-csw.scn"):continue
  var key:=id+"-csw";make_override(src,key,local)
  if index.has(key):updates[id]=index[key]
 var flat:=preload("res://authoring/v44/resort/flatten.gd").flatten(updates)
 current.merge(flat,true)
 var f:=FileAccess.open("res://assets/v44/resort/shell-index.json",FileAccess.WRITE);f.store_string(JSON.stringify(current));f.close()
 print("CSW neighbour cells ",flat," modified resources ",details);quit()
