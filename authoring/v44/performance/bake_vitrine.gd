extends SceneTree
## After strip_enclosed_pastries.py has written its exact native face array,
## repack only stock sections that actually depend on the old collider.
const OLD:="res://assets/v31/collision/70bd11efae64932c4af8e6f93c440c129b0278b80d6f81d75e15204c036d2042.res"
const DEST:="res://assets/v44/stream/fixtures/"
func _initialize()->void:
 if RenderingServer.get_video_adapter_name().is_empty():quit(2);return
 var source:=load(OLD) as ConcavePolygonShape3D
 var result:=source.duplicate(false) as ConcavePolygonShape3D
 var bytes:=FileAccess.get_file_as_bytes(OS.get_cmdline_user_args()[0])
 var coords:=bytes.to_float32_array()
 var faces:=PackedVector3Array()
 faces.resize(coords.size()/3)
 for i in faces.size():faces[i]=Vector3(coords[i*3],coords[i*3+1],coords[i*3+2])
 result.set_faces(faces)
 assert(ResourceSaver.save(result,DEST+"closed-vitrine.res",ResourceSaver.FLAG_COMPRESS)==OK)
 var collider:=load(DEST+"closed-vitrine.res") as ConcavePolygonShape3D
 var changed:Dictionary={}
 var hit:=0
 for folder:String in ["res://assets/v40retail/sales/","res://assets/v40/density/retail/legacy/","res://assets/v44/stream/shop-bays/"]:
  for file:String in DirAccess.get_files_at(folder):
   if not file.ends_with(".scn"):continue
   var path:=folder+file
   var relevant:=false
   for dep:String in ResourceLoader.get_dependencies(path):
    if dep.ends_with(OLD):relevant=true;break
   if not relevant:continue
   var original:Node3D=load(path).instantiate()
   var local:=0
   for shape:CollisionShape3D in original.find_children("*","CollisionShape3D",true,false):
    if shape.shape.resource_path!=OLD:continue
    assert(shape.get_parent().get_meta("v31_fixture",{}).get("asset","").ends_with("bakery_vitrine"))
    shape.shape=collider
    local+=1
   if local>0:
    var scene:=PackedScene.new()
    original.scene_file_path=""
    assert(scene.pack(original)==OK)
    var out:=DEST+folder.trim_suffix("/").get_file()+"-"+file
    assert(ResourceSaver.save(scene,out,ResourceSaver.FLAG_COMPRESS)==OK)
    changed[path]=out
    hit+=local
   original.free()
 var out:=FileAccess.open(DEST+"index.json",FileAccess.WRITE)
 out.store_string(JSON.stringify(changed));out.close()
 print("VITRINE preserved original glass/stand and trays: ",source.get_faces().size()/3," -> ",faces.size()/3," faces; ",hit," cases in ",changed.size()," stock sections")
 assert(hit>0)
 quit()
