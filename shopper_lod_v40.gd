extends MeshInstance3D
## One draw per distant ambient shopper, baked from that shopper's actual v39 costume and skeleton.
const Cast=preload("res://assets/characters/performer.gd")
const CAST_DIR="res://assets/characters/"
var cast_proxy:=false
const DIRECTORY := "res://assets/v40/people/"
const POSE_SHADER := preload("res://shopper_lod_v40.gdshader")
const SAMPLES := 12
static var profiles:Dictionary={}
static var palettes:Dictionary={}
static var lengths:Dictionary={}
var surface:ShaderMaterial
var family:String
var last_frame:=Vector3(-1,-1,-1)
static func load_profiles()->void:
 if profiles.is_empty():profiles=JSON.parse_string(FileAccess.get_file_as_string(DIRECTORY+"profiles.json"))
static func detail_scale(id:String)->float:
 if not Cast.use_original():return 1.0
 load_profiles()
 return float(profiles[id].scale)
static func lightweight_paths(id:String)->PackedStringArray:
 if not Cast.use_original():return PackedStringArray([CAST_DIR+Cast.wardrobe(id)+"-mid.res"])
 load_profiles()
 var p:Dictionary=profiles[id]
 var paths:=PackedStringArray([DIRECTORY+str(p.get("mesh",id))+".res"])
 if not palettes.has(p.family):paths.append(DIRECTORY+str(p.family)+"-pose.res")
 return paths
func v(a:Array)->Vector3:return Vector3(a[0],a[1],a[2])
func setup(id:String)->void:
 if not Cast.use_original():
  cast_proxy=true
  family=Cast.wardrobe(id)
  mesh=load(CAST_DIR+family+"-mid.res")
  surface=ShaderMaterial.new();surface.shader=POSE_SHADER
  surface.set_shader_parameter("pose_palette",mesh.surface_get_material(0).get_shader_parameter("pose_palette"))
  material_override=surface
  custom_aabb=mesh.custom_aabb
  return
 load_profiles()
 var profile:Dictionary=profiles[id]
 family=profile.family
 if not palettes.has(family):
  var image:Image=load(DIRECTORY+family+"-pose.res")
  palettes[family]=ImageTexture.create_from_image(image)
  lengths[family]=JSON.parse_string(FileAccess.get_file_as_string(DIRECTORY+family+".json")).dur
 mesh=load(DIRECTORY+str(profile.get("mesh",id))+".res")
 surface=ShaderMaterial.new();surface.shader=POSE_SHADER
 surface.set_shader_parameter("pose_palette",palettes[family])
 material_override=surface
 # The owner pivot exposes the same height used by stride calculations on the full rig.
 var scale_factor:=float(profile.scale)
 transform=Transform3D(Basis(v(profile.basis[0]),v(profile.basis[1]),v(profile.basis[2])),v(profile.origin)).scaled(Vector3.ONE/scale_factor)
 custom_aabb=AABB(Vector3(-.8,-.24,-.88),Vector3(1.6,2.68,1.76))
func sample(clip:String,seconds:float,gait:float,conversation:bool)->void:
 if cast_proxy:
  var cut:=4 if clip=="Pivot" else 1 if clip=="Walk" else 2 if clip=="Browse" else 3 if clip=="SitIdle" else 5 if clip=="SitDown" else 7 if clip=="StandUp" else 6 if conversation else 0
  var lengths_:Array=[3.125,1.667,2.5,2.083,1.667,1.35,3.667,1.35]
  var cyclic:=cut not in [5,7]
  var progress:=gait if cut in [1,4] else seconds/float(lengths_[cut])
  var frame:float=fposmod(progress,1.)*16. if cyclic else clampf(progress,0.,1.)*15.
  var a:=floori(frame)
  var b:=(a+1)%16 if cyclic else mini(a+1,15)
  surface.set_shader_parameter("frames",Vector3(cut*16+a,cut*16+b,frame-a))
  return
 var row:=7 if clip=="Pivot" else 1 if clip=="Walk" else 2 if clip=="Browse" else 3 if clip=="SitIdle" else 4 if clip=="SitDown" else 5 if clip=="StandUp" else 6 if conversation else 0
 var duration:float=maxf(.01,lengths[family][row])
 var phase:float=clampf(seconds/duration,0.,1.)*(SAMPLES-1) if row in [4,5] else fposmod(gait if row in [1,7] else seconds/duration,1.)*SAMPLES
 var f:=floori(phase)
 var pair:=Vector3(row*SAMPLES+f,row*SAMPLES+(mini(f+1,SAMPLES-1) if row in [4,5] else (f+1)%SAMPLES),phase-f)
 if pair!=last_frame:surface.set_shader_parameter("frames",pair);last_frame=pair
