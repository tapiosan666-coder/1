extends SceneTree
func _initialize()->void:
 var stage:=OS.get_cmdline_user_args()[0]
 for name_ in ["lantern-span","reed-span"]:
  var clip:=AudioStreamOggVorbis.load_from_file(stage.path_join(name_+".ogg"))
  clip.loop=true
  assert(ResourceSaver.save(clip,"res://assets/v44/acoustics/"+name_+".res")==OK)
 for i in 5:
  var stem:="span-step-%d"%i
  var sample:=AudioStreamWAV.load_from_file(stage.path_join(stem+".wav"))
  assert(ResourceSaver.save(sample,"res://assets/v44/acoustics/"+stem+".res",ResourceSaver.FLAG_COMPRESS)==OK)
 quit()
