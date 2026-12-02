extends SceneTree
## Reuse the new complexion and portrait lighting on the three existing studio
## head sculpts. Body geometry, cloth vertices and facial movements stay per cut.
const SHADER=preload("res://atelier_portrait_v41.gdshader")
const COMPLEXION=preload("res://assets/v41/people/shoppers/complexion.png")
const IRIS=preload("res://assets/v41/people/shoppers/hazel.png")
const PALETTES={
 "atelier":{"hair":"914f48","skin":"f5d7c9","iris":2},
 "harbor":{"hair":"495566","skin":"eac6b7","iris":3},
 "field":{"hair":"866344","skin":"f4d5b9","iris":1}
}
func _initialize():
 call_deferred("run")
func run():
 for cut in PALETTES:
  var model=load("res://assets/v39/people/shopper-"+cut+".glb").instantiate()
  var finishes={}
  for piece:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
   for i in piece.mesh.get_surface_count():
    var source:=piece.mesh.surface_get_material(i) as StandardMaterial3D
    if source==null or not source.resource_name.begins_with("Studio_"):continue
    var tag:=source.resource_name
    var tex:=source.albedo_texture
    var mat=ShaderMaterial.new()
    mat.shader=SHADER
    mat.resource_name=tag
    var finish=0
    var color=Color.WHITE
    if "Hair" in tag:
     finish=3
     color=Color(PALETTES[cut].hair)
     mat.set_shader_parameter("chroma_from_luma",true)
    elif "EyeIris" in tag:
     finish=2
     tex=IRIS
     mat.set_shader_parameter("iris_palette",PALETTES[cut].iris)
    elif tag.ends_with("_SKIN"):
     finish=1
     color=Color(PALETTES[cut].skin)
     if "Face_" in tag:tex=COMPLEXION
    elif "EyeWhite" in tag or "EyeHighlight" in tag:
     finish=2
     color=Color("fff9ed")
    elif "FaceMouth" in tag:color=Color("edc1b9")
    mat.set_shader_parameter("dye",color)
    mat.set_shader_parameter("finish",finish)
    mat.set_shader_parameter("textured",tex!=null)
    if tex!=null:mat.set_shader_parameter("albedo_map",tex)
    finishes["%s/%d"%[piece.name,i]]=mat
  var library=Resource.new()
  library.set_meta("materials",finishes)
  var path="res://assets/v40/people/finish-"+cut+".res"
  var error=ResourceSaver.save(library,path,ResourceSaver.FLAG_COMPRESS)
  print("STUDIO ",cut," ",finishes.size()," draw surfaces; save ",error)
  if error!=OK or finishes.size()!=10:
   quit(2)
   return
  model.free()
 quit()
