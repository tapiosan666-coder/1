extends SceneTree
## Bake the portrait finishes once. Source textures remain shared import resources;
## the game can stream this library and the model together.
const MODEL = "res://assets/v41/people/shoppers/Atelier.glb"
const LIBRARY = "res://assets/v41/people/shoppers/atelier-character.res"
const SHADER = preload("res://atelier_portrait_v41.gdshader")
const OUTLINE = preload("res://character_outline_v20.gdshader")
const DYES = {
 "Body_00_SKIN":["fbe5d6",1], "Face_00_SKIN":["fbe9dc",1],
 "FaceMouth_00_FACE":["e9b7b4",0], "EyeIris_00_EYE":["ffffff",2], "EyeWhite_00_EYE":["fff9f2",2],
 "FaceEyeline_00_FACE":["e4b7bc",0], "FaceBrow_00_FACE":["ecaf9a",0], "EyeHighlight_00_EYE":["fff9e5",2],
 "Hair_00_HAIR":["613e46",3], "HairBack_00_HAIR":["583842",3],
 "FY20_SageCardigan":["b77154",4], "FY20_SlateTrousers":["36475c",4], "FY20_IvoryKnit":["f5e5cf",4],
 "FY20_BrushedBrass":["d2ae70",6], "Shoes_01_CLOTH":["eee1ca",5],
 "Atelier_HoneyTwill":["d5a271",4], "Atelier_CocoaLeather":["593d37",5],
 "Atelier_Topstitch":["eac197",4], "Atelier_RussetPocket":["ad674e",4],
 "Atelier_PetrolSilk":["36777c",4], "Atelier_Champagne":["eee1af",6],
 "Atelier_Brass":["d7aa67",6], "Atelier_CopperBinding":["ae735a",5],
 "Atelier_SaddleSuede":["b98258",5], "Atelier_TwistedHair":["633f49",3],
 "Atelier_DenimSeam":["646f7e",4], "Atelier_DenimWelt":["44566b",4],
 "Atelier_HairRidge":["6a4851",3], "Atelier_SunlitLock":["71505a",3], "Atelier_GreenEnamel":["499e91",6]
}
func _initialize():
 call_deferred("run")
func run():
 var model=load(MODEL).instantiate()
 var finishes={}
 var shared={}
 for piece:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
  for i in piece.mesh.get_surface_count():
   var source:Material=piece.mesh.surface_get_material(i)
   var tag=source.resource_name
   if not DYES.has(tag):
    push_error("Missing portrait dye for "+tag)
    quit(2)
    return
   if not shared.has(tag):
    var entry=DYES[tag]
    var m=ShaderMaterial.new()
    m.resource_name=tag
    m.shader=SHADER
    m.set_shader_parameter("dye",Color(entry[0]))
    m.set_shader_parameter("finish",entry[1])
    m.set_shader_parameter("chroma_from_luma",tag=="Hair_00_HAIR" or tag=="HairBack_00_HAIR")
    if source is StandardMaterial3D and source.albedo_texture:
     m.set_shader_parameter("textured",true)
     m.set_shader_parameter("albedo_map",source.albedo_texture)
    if tag in ["Face_00_SKIN","FY20_SageCardigan","FY20_SlateTrousers"]:
     var edge=ShaderMaterial.new()
     edge.shader=OUTLINE
     edge.set_shader_parameter("width_m",.00037 if tag=="Face_00_SKIN" else .00060)
     m.next_pass=edge
    shared[tag]=m
   finishes[str(piece.name)+"/"+str(i)]=shared[tag]
 var result=Resource.new()
 result.set_meta("materials",finishes)
 var err=ResourceSaver.save(result,LIBRARY,ResourceSaver.FLAG_COMPRESS)
 print("PORTRAIT FINISH ",finishes.size()," slots / ",shared.size()," materials, save ",err)
 model.free()
 quit(0 if err==OK else 1)
