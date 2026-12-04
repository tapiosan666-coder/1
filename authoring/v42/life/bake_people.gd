extends SceneTree
## Bakes the existing licensed mall wardrobe into shared GPU-skinned costume meshes.
## The apron cloth and props follow the same joint matrices as the wearer's clothing.
const OUT:="res://assets/v42/life/"
const SRC:="res://assets/v40/people/"
const MODELS:={
 "cashier":["V18-A-17","apron"],"barista":["V18-C-06","apron"],"clerk":["V18-B-22","stock"],
 "market":["V18-A-31","stock"],"diner":["V18-C-24","cup"],"reader":["V18-A-19","guide"],
 "visitor":["V18-A-12",""],"jacket":["V18-B-35",""],"linen":["V18-B-03",""],
 "atelier":["V18-A-02","studio"],"harbor":["V18-B-04","studio"],"field":["V18-C-05","studio"]}
var full_source:=""
var arrays:Array
func _initialize()->void:run.call_deferred()
func affine(img:Image,b:int,r:int)->Transform3D:
 var x:=img.get_pixel(b*3,r);var y:=img.get_pixel(b*3+1,r);var z:=img.get_pixel(b*3+2,r)
 return Transform3D(Basis(Vector3(x.r,y.r,z.r),Vector3(x.g,y.g,z.g),Vector3(x.b,y.b,z.b)),Vector3(x.a,y.a,z.a))
func record(img:Image,b:int,row:int,t:Transform3D)->void:
 for j in 3:img.set_pixel(b*3+j,row,Color(t.basis.x[j],t.basis.y[j],t.basis.z[j],t.origin[j]))
func pose_material(family:String)->void:
 var input:=load(SRC+family+"-pose.res") as Image
 var img:=input
 if family=="street":
  var packed:=load("res://assets/v19/character/shopper-motion.scn") as PackedScene
  var actor:=packed.instantiate()
  var skel:=actor.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
  img=Image.create(input.get_width(),13*12,false,Image.FORMAT_RGBAH)
  img.blit_rect(input,Rect2i(0,0,input.get_width(),input.get_height()),Vector2i.ZERO)
  for clip in range(8,13):
   for k in 12:
    var phase:=TAU*k/12.
    var lift:float=.5-.5*cos(phase);var nod:=sin(phase)
    var base:=3*12+k if clip==12 else k
    var original:Array[Transform3D]=[];var edited:Array[Transform3D]=[]
    for b in skel.get_bone_count():
     var rest:=skel.get_bone_global_rest(b);var parent:=skel.get_bone_parent(b)
     original.append(affine(input,b,base)*rest)
     var local:=original[b] if parent<0 else original[parent].affine_inverse()*original[b]
     var e:=Vector3.ZERO
     match b:
      1:
       if clip==8:e=Vector3(.25+.52*lift,0.,-.13)
       if clip==10:e=Vector3(.14+.18*lift,0.,-.16)
       if clip==9:e=Vector3(.14,0.,-.09)
      2:
       if clip==8:e.x=.26+.28*lift
       if clip==10:e.x=.62
      3:
       if clip==8:e=Vector3(.39+.66*lift,-.16,.12)
       if clip==9:e=Vector3(.28+.58*lift,.11*nod,.15)
       if clip==10:e=Vector3(.46,.08,.12)
       if clip==11:e=Vector3(.15+.46*lift,.12,.11)
       if clip==12:e=Vector3(.20+.28*lift,-.19,.11)
      4:
       if clip==8:e.x=.17+.23*(1.-lift)
       if clip==9:e.x=.37+.51*(1.-lift)
       if clip==10:e.x=1.+.12*lift
       if clip==11:e.x=.27+.34*lift
       if clip==12:e.x=.64+.88*lift
      9:
       e.x=-.08*lift if clip in [8,9,10] else .035*nod
       e.y=.12*nod if clip in [8,10,11] else .06*nod
     local.basis=local.basis*Basis.from_euler(e)
     edited.append(local if parent<0 else edited[parent]*local)
     record(img,b,clip*12+k,edited[b]*rest.affine_inverse())
  actor.free()
 var mat:=ShaderMaterial.new();mat.shader=load(OUT+"visitors.gdshader")
 mat.set_shader_parameter("pose_palette",ImageTexture.create_from_image(img))
 if family=="street":
  var face:=Image.load_from_file(OUT+"portrait.png")
  face.generate_mipmaps()
  mat.set_shader_parameter("facial_paint",ImageTexture.create_from_image(face))
  mat.set_shader_parameter("use_face_paint",true)
 assert(ResourceSaver.save(mat,OUT+family+".res",ResourceSaver.FLAG_COMPRESS)==OK)
# Counter-clockwise outward quads are indexed clockwise for Godot's front face.
func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:Color,joint:int)->void:
 var norm:Vector3=(b-a).cross(c-a).normalized()
 var first:int=arrays[Mesh.ARRAY_VERTEX].size()
 for p:Vector3 in [a,b,c,d]:
  arrays[Mesh.ARRAY_VERTEX].append(p);arrays[Mesh.ARRAY_NORMAL].append(norm)
  arrays[Mesh.ARRAY_COLOR].append(color);arrays[Mesh.ARRAY_TEX_UV].append(Vector2(joint,joint));arrays[Mesh.ARRAY_TEX_UV2].append(Vector2.ZERO)
 for off in [0,2,1,0,3,2]:arrays[Mesh.ARRAY_INDEX].append(first+off)
func cloth_piece(x1:float,x2:float,y1:float,y2:float,depth:float,color:Color)->void:
 var pts:Array[Vector3]=[]
 for q:Vector2 in [Vector2(x1,y1),Vector2(x1,y2),Vector2(x2,y2),Vector2(x2,y1)]:
  var z:float=-depth+.065*pow(absf(q.x)/.28,2.)
  pts.append(Vector3(q.x,q.y,z))
 quad(pts[0],pts[1],pts[2],pts[3],color,0)
func apron(model:String)->void:
 var textile:=Color("#236469") if model=="cashier" else Color("#803e39") if model=="barista" else Color("#42566e") if model=="clerk" else Color("#6e613d")
 var thread:=textile.lightened(.20)
 # Five tailored tapered bands; convex front follows the ribcage and the hips.
 var levels:=[[.69,.228,.212],[.82,.248,.211],[1.05,.225,.208],[1.18,.205,.185],[1.37,.149,.172]]
 for j in range(levels.size()-1):
  var lower:Array=levels[j];var upper:Array=levels[j+1]
  for i in 12:
   var pts:Array[Vector3]=[]
   for corner:Array in [[lower,i],[upper,i],[upper,i+1],[lower,i+1]]:
    var h:Array=corner[0];var u:float=float(corner[1])/6.-1.
    pts.append(Vector3(u*h[1],h[0],-float(h[2])+.059*u*u+.006*sin(7.*u)*maxf(0.,1.-float(h[0]))))
   quad(pts[0],pts[1],pts[2],pts[3],textile if i%5 else textile.lightened(.025),0)
 for side:float in [-1.,1.]:
  var pts:=[Vector3(side*.106,1.355,-.166),Vector3(side*.117,1.448,-.112),Vector3(side*.117,1.489,-.052),Vector3(side*.113,1.49,.010),Vector3(side*.087,1.466,.067)]
  for i in range(pts.size()-1):
   var a:Vector3=pts[i];var b:Vector3=pts[i+1];var width:=Vector3(.012,0,0)
   quad(a-width,b-width,b+width,a+width,thread,0)
 cloth_piece(-.117,.117,.87,1.005,.218,textile.darkened(.12))
 cloth_piece(-.119,.119,.998,1.008,.220,thread)
 cloth_piece(.033,.105,1.285,1.317,.18,Color("#ece7cd"))
func prop_box(center:Vector3,size:Vector3,col:Color,j:int)->void:
 var m:=BoxMesh.new();m.size=size
 var a:=m.get_mesh_arrays()
 var index:int=arrays[Mesh.ARRAY_VERTEX].size()
 for i in a[Mesh.ARRAY_VERTEX].size():
  arrays[Mesh.ARRAY_VERTEX].append(center+a[Mesh.ARRAY_VERTEX][i]);arrays[Mesh.ARRAY_NORMAL].append(a[Mesh.ARRAY_NORMAL][i]);arrays[Mesh.ARRAY_COLOR].append(col)
  arrays[Mesh.ARRAY_TEX_UV].append(Vector2(j,j));arrays[Mesh.ARRAY_TEX_UV2].append(Vector2.ZERO)
 for n:int in a[Mesh.ARRAY_INDEX]:arrays[Mesh.ARRAY_INDEX].append(index+n)
func cup()->void:
 var center:=Vector3(.365,.755,-.038)
 var layers:=[[0.,.020,"#465b56"],[.065,.031,"#66837b"],[.090,.034,"#ded5b3"],[.095,.038,"#423d38"],[.103,.036,"#423d38"]]
 for i in range(layers.size()-1):
  for j in 12:
   var pts:Array[Vector3]=[]
   for ix:Array in [[i,j],[i+1,j],[i+1,j+1],[i,j+1]]:
    var q:Array=layers[ix[0]];var ang:=float(ix[1])*TAU/12.
    pts.append(center+Vector3(sin(ang)*q[1],q[0],cos(ang)*q[1]))
   quad(pts[3],pts[2],pts[1],pts[0],Color(layers[i][2]),4)
func distance_mesh(cell:float,mat:Material)->ArrayMesh:
 # Preserve joint and pigment boundaries while reducing silhouettes smaller
 # than a few pixels. All triangles come from the original garment topology.
 var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var colors:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
 var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
 var ids:=PackedInt32Array();var lookup:Dictionary={}
 var repr:=PackedInt32Array();var error:=PackedFloat32Array()
 for i in verts.size():
  var p:=verts[i];var c:=colors[i]
  var pigment:=roundi(c.r*3.)*16+roundi(c.g*3.)*4+roundi(c.b*3.)
  var xyz:=Vector3i((p/cell).round())
  var key:=Vector4i(xyz.x,xyz.y,xyz.z,roundi(uv[i].x)*64+pigment)
  var diff:=p.distance_squared_to(Vector3(xyz)*cell)
  var j:int=lookup.get(key,-1)
  if j<0:
   j=repr.size();lookup[key]=j;repr.append(i);error.append(diff)
  elif diff<error[j]:repr[j]=i;error[j]=diff
  ids.append(j)
 var indices:=PackedInt32Array();var seen:Dictionary={}
 var original:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
 for i in range(0,original.size(),3):
  var a:=ids[original[i]];var b:=ids[original[i+1]];var c:=ids[original[i+2]]
  if a==b or b==c or c==a:continue
  var key:=Vector3i(mini(a,mini(b,c)),a+b+c,maxi(a,maxi(b,c)))
  if seen.has(key):continue
  seen[key]=true;indices.append(a);indices.append(b);indices.append(c)
 var arr:=[];arr.resize(Mesh.ARRAY_MAX)
 for attr in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR]:
  arr[attr]=arrays[attr].slice(0,0)
  for i in repr:arr[attr].append(arrays[attr][i])
 arr[Mesh.ARRAY_INDEX]=indices
 var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr);mesh.surface_set_material(0,mat)
 return mesh
func costume(key:String)->void:
 var info:Array=MODELS[key];var path:=SRC+str(info[0])+".res"
 if info[1]!="studio":path=full_source.path_join(str(info[0])+".res")
 var original:=load(path) as ArrayMesh
 arrays=original.surface_get_arrays(0)
 arrays[Mesh.ARRAY_TANGENT]=null
 if info[1] in ["apron","stock"]:apron(key)
 if info[1]=="stock":
  prop_box(Vector3(.36,.788,-.054),Vector3(.124,.089,.099),Color("#bc9470"),4)
  prop_box(Vector3(.36,.789,-.106),Vector3(.076,.044,.004),Color("#f2e5c4"),4)
 if info[1]=="guide":
  prop_box(Vector3(.362,.788,-.033),Vector3(.109,.151,.012),Color("#50898e"),4)
  prop_box(Vector3(.362,.801,-.040),Vector3(.086,.012,.002),Color("#f5e6b7"),4)
 if info[1]=="cup":cup()
 # Godot's projection-based LOD selection works with GPU-skinning: all LOD
 # indices index the same original vertices and their packed joint weights.
 var out:=ArrayMesh.new()
 out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 out.surface_set_material(0,load(OUT+("studio" if info[1]=="studio" else "street")+".res"))
 assert(ResourceSaver.save(out,OUT+key+".res",ResourceSaver.FLAG_COMPRESS)==OK)
 var distant:=distance_mesh(.065,out.surface_get_material(0))
 assert(ResourceSaver.save(distant,OUT+key+"-mid.res",ResourceSaver.FLAG_COMPRESS)==OK)
 print(key," mid ",distant.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()/3," near triangles ",arrays[Mesh.ARRAY_INDEX].size()/3)
func run()->void:
 full_source=OS.get_cmdline_user_args()[0]
 pose_material("street");pose_material("studio")
 for key:String in MODELS:costume(key)
 quit()
