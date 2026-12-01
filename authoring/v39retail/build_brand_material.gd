extends SceneTree
const DIR:="res://assets/v39retail/"
func image_texture(name_:String,file:String,mips:bool,mode:int)->Texture2D:
 var img:=Image.load_from_file(DIR+file)
 assert(not img.is_empty())
 if mips:img.generate_mipmaps()
 var tex:=PortableCompressedTexture2D.new()
 tex.set_keep_compressed_buffer(true)
 tex.create_from_image(img,mode,false,.94)
 var path:=DIR+name_+".res"
 assert(ResourceSaver.save(tex,path,ResourceSaver.FLAG_COMPRESS)==OK)
 return load(path) as Texture2D
func _initialize():
 var ink:=ShaderMaterial.new()
 ink.shader=load(DIR+"tenant_print.gdshader")
 ink.set_shader_parameter("editions",image_texture("print-texture","editions.webp",true,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY))
 ink.set_shader_parameter("mastheads",image_texture("brand-texture","mastheads.webp",true,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY))
 ink.set_shader_parameter("addresses",image_texture("tenant-map","addresses.png",false,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS))
 assert(ResourceSaver.save(ink,DIR+"print.tres")==OK)
 print("Retail brand-addressed print ready")
 quit()
