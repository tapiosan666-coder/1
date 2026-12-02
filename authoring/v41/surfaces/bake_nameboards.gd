extends SceneTree
## Finish only primary store fascia rectangles measured on the production mesh.
## Batch small metalwork to one coloured surface per spatial cell, with no
## collisions or lights. Leave incomplete and off-axis legacy panels alone.
const DIR="res://assets/v41/frontages/"
var batches:Dictionary={}
var stats:Dictionary={}
var observed:Dictionary={}
var bronze:=Color("#bc945f")
var ink:=Color("#263f49")
var honey:=Color("#a67b4b")
var mint:=Color("#3e6b66")
var clay:=Color("#a05e45")
var enamel:=Color("#ece0ba")
var current:SurfaceTool
var basis:Basis
var origin:Vector3
func add_tri(a:Vector3,b:Vector3,c:Vector3,color:Color)->void:
 var normal:Vector3=(basis*(c-a).cross(b-a)).normalized()
 for p in [a,b,c]:
  current.set_color(color)
  current.set_normal(normal)
  current.add_vertex(origin+basis*p)
func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:Color)->void:
 add_tri(a,b,c,color);add_tri(a,c,d,color)
# A continuous extrusion along the fascia. The polyline describes folds in
# height and depth, including sloped faces catching the atrium sky.
func mould(left:float,right:float,section:PackedVector2Array,palette:Array)->void:
 for i in section.size()-1:
  var a:=section[i];var b:=section[i+1]
  quad(Vector3(left,a.x,a.y),Vector3(left,b.x,b.y),Vector3(right,b.x,b.y),Vector3(right,a.x,a.y),palette[i])
 var end_section:=Geometry2D.triangulate_polygon(section)
 for i in range(0,end_section.size(),3):
  var a:=section[end_section[i]];var b:=section[end_section[i+1]];var c:=section[end_section[i+2]]
  add_tri(Vector3(left,a.x,a.y),Vector3(left,b.x,b.y),Vector3(left,c.x,c.y),palette[0])
  add_tri(Vector3(right,c.x,c.y),Vector3(right,b.x,b.y),Vector3(right,a.x,a.y),palette[0])

func fit(b:Dictionary,points:Array)->void:
 var normal:=Vector3(b.normal[0],0.,b.normal[1]).normalized()
 var tangent:=Vector3.UP.cross(normal)
 var nominal:=Vector3(b.sign_position[0],b.sign_position[1],b.sign_position[2])
 var planes:Dictionary={}
 for row in points:
  var p:=Vector3(row[0],row[1],row[2])-nominal
  var depth:=p.dot(normal)
  if absf(depth)>.6:continue
  var key:=roundi(depth*110.)
  if not planes.has(key):planes[key]=[]
  planes[key].append(Vector2(p.dot(tangent),p.y))
 var winner:=Rect2()
 var found:=false
 var best:=999.
 var plane:=0.
 for k in planes:
  var ends:Array=planes[k]
  if ends.size()<4:continue
  var bounds:=Rect2(ends[0],Vector2.ZERO)
  for uv in ends:bounds=bounds.expand(uv)
  if bounds.size.x<1.05 or bounds.size.x>float(b.max_width_m)+.09 or bounds.size.y<.27 or bounds.size.y>.91:continue
  # A real rectangular print has all four corners, including the two on its
  # bottom edge. Skip nearby multi-panel joints and clipped canopy artwork.
  var corners_ok:=true
  for u in [bounds.position.x,bounds.end.x]:
   for v in [bounds.position.y,bounds.end.y]:
    var distance:=INF
    for a:Vector2 in ends:distance=minf(distance,a.distance_to(Vector2(u,v)))
    if distance>.023:corners_ok=false
  var score:=absf(bounds.get_center().x)+absf(float(k)/110.)
  if corners_ok and score<best:
   winner=bounds;best=score;found=true;plane=float(k)/110.
 if not found:return
 var center:=nominal+tangent*winner.get_center().x+Vector3.UP*winner.get_center().y+normal*plane
 var level:float={"B1":-5.35,"1F":0.,"2F":5.525,"3F":10.875,"RF":16.4}[b.floor]
 if center.y-winner.size.y*.5-level < 2.5:return
 var cx:=floori(center.x/48.);var cz:=floori(center.z/48.)
 var key:="%s_%d_%d"%[b.floor,cx,cz]
 var cell_origin:=Vector3((cx+.5)*48.,level,(cz+.5)*48.)
 if not batches.has(key):
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
  batches[key]=[cell_origin,st,0.]
 var cell:Array=batches[key]
 cell[2]=maxf(cell[2],Vector2(center.x-cell_origin.x,center.z-cell_origin.z).length()+winner.size.x*.5+.20)
 current=cell[1]
 origin=center-cell_origin
 basis=Basis(tangent,Vector3.UP,normal)
 var w:=winner.size.x*.5
 var h:=winner.size.y*.5
 # Back returns wrap the existing sign: floating meshes and invented door
 # widths would undermine both the silhouetted edges and the shop register.
 if b.wing=="A":
  mould(-w-.024,w+.024,PackedVector2Array([Vector2(h,-.014),Vector2(h+.063,-.014),Vector2(h+.054,.038),Vector2(h+.019,.080),Vector2(h-.002,.062)]),[ink,bronze,bronze,ink])
  mould(-w-.024,w+.024,PackedVector2Array([Vector2(-h,-.014),Vector2(-h-.041,-.014),Vector2(-h-.052,.028),Vector2(-h-.024,.054),Vector2(-h+.002,.044)]),[ink,ink,bronze,bronze])
 elif b.wing=="B":
  mould(-w-.030,w+.030,PackedVector2Array([Vector2(h,-.022),Vector2(h+.088,-.022),Vector2(h+.070,.056),Vector2(h+.042,.096),Vector2(h+.025,.101),Vector2(h,.068)]),[honey,mint,honey,bronze,honey])
  mould(-w-.014,w+.014,PackedVector2Array([Vector2(-h,-.015),Vector2(-h-.048,-.015),Vector2(-h-.057,.063),Vector2(-h-.011,.083),Vector2(-h+.003,.051)]),[mint,honey,honey,mint])
 else:
  mould(-w-.055,w+.055,PackedVector2Array([Vector2(h,-.015),Vector2(h+.106,-.015),Vector2(h+.124,.026),Vector2(h+.051,.178),Vector2(h+.025,.176),Vector2(h+.030,.139),Vector2(h,.035)]),[mint,enamel,clay,clay,enamel,enamel])
  mould(-w-.018,w+.018,PackedVector2Array([Vector2(-h,-.015),Vector2(-h-.044,-.015),Vector2(-h-.048,.048),Vector2(-h+.002,.048)]),[mint,clay,enamel])
 for side:float in [-1.,1.]:
  var lo:=w*side-.021;var hi:=w*side+.021
  mould(lo,hi,PackedVector2Array([Vector2(-h,.005),Vector2(-h,.038),Vector2(h,.038),Vector2(h,.005)]),
   [bronze if b.wing!="C" else enamel,ink if b.wing=="A" else (honey if b.wing=="B" else mint),bronze])
 stats[str(b.wing)+"/"+str(b.floor)]=int(stats.get(str(b.wing)+"/"+str(b.floor),0))+1
 observed[b.store_id]=[snappedf(center.x,.001),snappedf(center.y,.001),snappedf(center.z,.001),snappedf(winner.size.x,.001),snappedf(winner.size.y,.001)]
func run()->void:
 var args:=OS.get_cmdline_user_args()
 if args.size()!=2:push_error("Specify surveyed shop triangles JSON and verification output directory after --.");quit(2);return
 var input:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(args[0]))
 for b:Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://source/v17/brands.json")):
  if input.has(b.store_id):fit(b,input[b.store_id])
 if observed.size()<100:push_error("Insufficient native shop signs measured; original catalog remains untouched.");quit(2);return
 var mat:=StandardMaterial3D.new();mat.vertex_color_use_as_albedo=true;mat.vertex_color_is_srgb=true
 mat.metallic=.39;mat.roughness=.43;mat.cull_mode=BaseMaterial3D.CULL_DISABLED
 var error:=ResourceSaver.save(mat,DIR+"enamel.tres")
 if error!=OK:push_error("Cannot save nameboard material");quit(2);return
 mat=load(DIR+"enamel.tres")
 var index:Array=[]
 for k in batches:
  var data:Array=batches[k]
  var p:Vector3=data[0]
  var surface:SurfaceTool=data[1]
  surface.set_material(mat);surface.index()
  var mesh:=MeshInstance3D.new()
  mesh.name="Rebated_nameboards";mesh.mesh=surface.commit()
  mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  var section:=Node3D.new();section.name="Shopfront";section.position=p
  section.add_child(mesh);mesh.owner=section
  var packed:=PackedScene.new();error=packed.pack(section)
  var path:String=DIR+k+".scn"
  if error!=OK or ResourceSaver.save(packed,path,ResourceSaver.FLAG_COMPRESS)!=OK:push_error("Cannot save "+path);quit(2);return
  index.append([path,p.x,p.y,p.z,snappedf(data[2],.01)])
  section.free()
 FileAccess.open(DIR+"index.json",FileAccess.WRITE).store_string(JSON.stringify(index))
 FileAccess.open(args[1]+"/native-nameboards.json",FileAccess.WRITE).store_string(JSON.stringify({"fitted_ids":observed,"districts":stats,"cells":index.size()}, " "))
 print("PHYSICAL FASCIA ",observed.size()," / ",index.size()," batches, ",stats)
 quit()
func _initialize():call_deferred("run")
