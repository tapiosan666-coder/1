extends MeshInstance3D
## One draw per distant ambient shopper, baked from that shopper's actual v39 costume and skeleton.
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
 load_profiles()
 return float(profiles[id].scale)
static func lightweight_paths(id:String)->PackedStringArray:
 load_profiles()
 var p:Dictionary=profiles[id]
 var paths:=PackedStringArray([DIRECTORY+str(p.get("mesh",id))+".res"])
 if not palettes.has(p.family):paths.append(DIRECTORY+str(p.family)+"-pose.res")
 return paths
func v(a:Array)->Vector3:return Vector3(a[0],a[1],a[2])
func setup(id:String)->void:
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
 var row:=7 if clip=="Pivot" else 1 if clip=="Walk" else 2 if clip=="Browse" else 3 if clip=="SitIdle" else 4 if clip=="SitDown" else 5 if clip=="StandUp" else 6 if conversation else 0
 var duration:float=maxf(.01,lengths[family][row])
 var phase:float=clampf(seconds/duration,0.,1.)*(SAMPLES-1) if row in [4,5] else fposmod(gait if row in [1,7] else seconds/duration,1.)*SAMPLES
 var f:=floori(phase)
 var pair:=Vector3(row*SAMPLES+f,row*SAMPLES+(mini(f+1,SAMPLES-1) if row in [4,5] else (f+1)%SAMPLES),phase-f)
 if pair!=last_frame:surface.set_shader_parameter("frames",pair);last_frame=pair
