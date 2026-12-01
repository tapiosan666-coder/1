extends RefCounted
## The fitted head shares the v20 stylized facial atlas. Every cut has a different jaw, eye colour and hair profile.
const TOON:Shader = preload("res://character_toon_v20.gdshader")
const COMPLEXION:Shader = preload("res://shopper_complexion_v39.gdshader")
static var material_cache:Dictionary={}
static func apply(model:Node3D, cut:String)->MeshInstance3D:
 var face:MeshInstance3D=null
 var library:Resource=load("res://assets/v40/people/finish-"+cut+".res")
 var finishes:Dictionary=library.get_meta("materials") if library else {}
 for piece in model.find_children("*","MeshInstance3D",true,false):
  var mi:=piece as MeshInstance3D
  if mi.name=="StudioFace":face=mi
  for i in mi.mesh.get_surface_count():
   var slot:=str(mi.name)+"/"+str(i)
   if finishes.has(slot):
    mi.set_surface_override_material(i,finishes[slot]);continue
   var old:=mi.mesh.surface_get_material(i) as StandardMaterial3D
   if old==null or not old.resource_name.begins_with("Studio_"):continue
   var tag:=old.resource_name
   var key:=cut+tag
   var cached:ShaderMaterial=material_cache[key].get_ref() if material_cache.has(key) else null
   if cached==null:
    var mat:=ShaderMaterial.new()
    mat.shader=TOON
    mat.set_shader_parameter("has_texture",old.albedo_texture!=null)
    if old.albedo_texture!=null:mat.set_shader_parameter("base_texture",old.albedo_texture)
    var tint:=Color.WHITE
    var fill:=.67
    if "Hair" in tag:
     tint={"field":Color("#795d47"),"harbor":Color("#3c4757"),"atelier":Color("#965f55")}[cut]
     mat.set_shader_parameter("recolor",true)
     fill=.52
    elif "EyeIris" in tag:
     tint={"field":Color("#93713c"),"harbor":Color("#477d79"),"atelier":Color("#76536d")}[cut]
     mat.set_shader_parameter("recolor",true)
     mat.set_shader_parameter("recolor_floor",.025)
     mat.set_shader_parameter("recolor_exponent",.70)
     fill=.76
    if tag.ends_with("_SKIN") and old.albedo_texture!=null:
     mat.shader=COMPLEXION
     mat.set_shader_parameter("base_texture",old.albedo_texture)
     mat.set_shader_parameter("face_atlas","Face_" in tag)
     tint={"field":Color("#edd2b9"),"harbor":Color("#e4c3b4"),"atelier":Color("#efd2c5")}[cut]
    else:
     mat.set_shader_parameter("fill",fill)
    mat.set_shader_parameter("tint",tint)
    cached=mat
    material_cache[key]=weakref(mat)
   mi.set_surface_override_material(i,cached)
 return face
