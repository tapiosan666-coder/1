extends SceneTree
func _initialize()->void:
 var image:=Image.load_from_file(OS.get_cmdline_user_args()[0])
 image.generate_mipmaps()
 var e:=ResourceSaver.save(ImageTexture.create_from_image(image),"res://assets/v43/lighting/silhouette.res",ResourceSaver.FLAG_COMPRESS)
 quit(e)
