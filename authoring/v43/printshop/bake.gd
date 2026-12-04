extends SceneTree
func _initialize()->void:
 var p:=OS.get_cmdline_user_args()[0]
 for pair:Array in [[p+"/prints.png","res://assets/v42/commons/editions.res"],[p+"/seasons.png","res://assets/v42/commons/season-editions.res"],["res://assets/v40/density/basement/market-editions.png","res://assets/v40/density/basement/printed-atlas.res"]]:
  var im:=Image.load_from_file(pair[0]);im.generate_mipmaps()
  var tex:=PortableCompressedTexture2D.new();tex.set_keep_compressed_buffer(true)
  tex.create_from_image(im,PortableCompressedTexture2D.COMPRESSION_MODE_BPTC)
  if ResourceSaver.save(tex,pair[1],ResourceSaver.FLAG_COMPRESS)!=OK:quit(1);return
 quit()
