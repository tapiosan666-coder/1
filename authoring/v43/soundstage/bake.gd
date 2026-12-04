extends SceneTree
func _initialize()->void:
 var directory:=OS.get_cmdline_user_args()[0]
 for f:String in DirAccess.get_files_at(directory):
  if f.get_extension()!="ogg":continue
  var clip:=AudioStreamOggVorbis.load_from_file(directory.path_join(f))
  if not clip:quit(1);return
  clip.loop=not f.begins_with("pa-")
  var path:="res://assets/v43/soundstage/"+f.get_basename()+".res"
  if ResourceSaver.save(clip,path)!=OK:quit(2);return
  var round_trip:=ResourceLoader.load(path) as AudioStreamOggVorbis
  if round_trip==null or round_trip.get_length()<10.:quit(3);return
  print(f," ",round_trip.get_length())
 quit()
