extends SceneTree
const ASSETS="res://assets/v40/density/galleries/"
func clock_pointer(length:float,width:float,tail:float,tint:Color,material:Material)->ArrayMesh:
 var corners=PackedVector2Array([Vector2(0,length),Vector2(width,.18*length),Vector2(width*.52,-tail),Vector2(-width*.52,-tail),Vector2(-width,.18*length)])
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(material)
 var idx=Geometry2D.triangulate_polygon(corners)
 for j in range(0,idx.size(),3):
  for k in [2,1,0]:
   var v=corners[idx[j+k]];st.set_color(tint);st.set_normal(Vector3.BACK);st.add_vertex(Vector3(v.x,v.y,0))
 return st.commit()

func mount_clock(exhibit:Node3D,owner_node:Node3D,material:Material):
 exhibit.set_script(load(ASSETS+"clock.gd"))
 var hands={"Hour":[.36,.032,.06,Color("#f9f0d8")],"Minute":[.54,.022,.08,Color("#e4c18a")],"Second":[.61,.010,.12,Color("#ef865d")]}
 var meshes={}
 for key in hands:
  var q=hands[key];meshes[key]=clock_pointer(q[0],q[1],q[2],q[3],material)
 for front in [true,false]:
  var face=Node3D.new();face.name="DialFront" if front else "DialBack";exhibit.add_child(face);face.owner=owner_node;face.position=Vector3(-1.16,1.62,.064 if front else -.38)
  if not front:face.rotation.y=PI
  var i=0
  for key in hands:
   var hand=MeshInstance3D.new();hand.mesh=meshes[key];hand.name=key;hand.position.z=i*.008
   face.add_child(hand);hand.owner=owner_node;i+=1

func _initialize():
 var w=OS.get_cmdline_user_args()[0]
 var entries=JSON.parse_string(FileAccess.get_file_as_string(w.path_join("geometry.json")))
 var materials={}
 var atlas=Image.load_from_file(w.path_join("atlas.png"))
 atlas.generate_mipmaps()
 var tex=ImageTexture.create_from_image(atlas)
 if ResourceSaver.save(tex,ASSETS+"edition.res",ResourceSaver.FLAG_COMPRESS)!=OK:quit(1);return
 tex=ResourceLoader.load(ASSETS+"edition.res")
 var wall=Image.load_from_file(w.path_join("wall.png"));wall.generate_mipmaps()
 if ResourceSaver.save(ImageTexture.create_from_image(wall),ASSETS+"edition-wall.res",ResourceSaver.FLAG_COMPRESS)!=OK:quit(1);return
 var wall_tex=ResourceLoader.load(ASSETS+"edition-wall.res")
 for key in ["metal","stone","glaze","timber","paint","fabric","luminous","print","graphic"]:
  var m=StandardMaterial3D.new()
  m.vertex_color_use_as_albedo=true
  m.vertex_color_is_srgb=true
  m.roughness={"metal":.38,"glaze":.26,"stone":.69,"timber":.73,"paint":.62,"fabric":.86,"luminous":.7,"print":.78,"graphic":.76}[key]
  if key=="metal":m.metallic=.47
  if key in ["fabric","print"]:m.cull_mode=BaseMaterial3D.CULL_DISABLED
  if key=="print" or key=="graphic":
   m.albedo_texture=tex if key=="print" else wall_tex
   m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
  if key=="luminous":
   m.emission_enabled=true;m.emission=Color("#f5d8a4");m.emission_energy_multiplier=.38
  var path=ASSETS+key+".res"
  if ResourceSaver.save(m,path)!=OK:quit(1);return
  materials[key]=ResourceLoader.load(path)
 var index=[]
 for spec in entries:
  var rootnode=Node3D.new();rootnode.name=spec.id
  var exhibit=Node3D.new();rootnode.add_child(exhibit);exhibit.owner=rootnode;exhibit.name="Exhibit"
  var xyz=spec.pos;exhibit.position=Vector3(xyz[0],xyz[1],xyz[2]);exhibit.rotation.y=spec.yaw
  var mesh=ArrayMesh.new()
  for s in spec.surfaces:
   var f=FileAccess.open(w.path_join(s[1]),FileAccess.READ)
   var nv=f.get_32();var ni=f.get_32();var b=f.get_buffer(nv*36)
   var v=PackedVector3Array();var n=PackedVector3Array();var col=PackedColorArray();var uv=PackedVector2Array()
   v.resize(nv);n.resize(nv);col.resize(nv);uv.resize(nv)
   for j in nv:
    var o=j*36
    v[j]=Vector3(b.decode_float(o),b.decode_float(o+4),b.decode_float(o+8))
    n[j]=Vector3(b.decode_float(o+12),b.decode_float(o+16),b.decode_float(o+20))
    uv[j]=Vector2(b.decode_float(o+24),b.decode_float(o+28))
    col[j]=Color8(b[o+32],b[o+33],b[o+34])
   var ix=f.get_buffer(ni*4).to_int32_array()
   var a=[];a.resize(Mesh.ARRAY_MAX);a[Mesh.ARRAY_VERTEX]=v;a[Mesh.ARRAY_NORMAL]=n;a[Mesh.ARRAY_COLOR]=col;a[Mesh.ARRAY_TEX_UV]=uv;a[Mesh.ARRAY_INDEX]=ix
   mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
   mesh.surface_set_material(mesh.get_surface_count()-1,materials[s[0]])
  var figure=MeshInstance3D.new();figure.mesh=mesh;figure.name="Collection";exhibit.add_child(figure);figure.owner=rootnode
  var body=StaticBody3D.new();body.name="Plinth";exhibit.add_child(body);body.owner=rootnode
  for q in spec.collision:
   var shape=BoxShape3D.new();shape.size=Vector3(q[1][0],q[1][1],q[1][2])
   var cs=CollisionShape3D.new();cs.shape=shape;cs.position=Vector3(q[0][0],q[0][1],q[0][2]);body.add_child(cs);cs.owner=rootnode
  if spec.id=="B_clock_workshop":mount_clock(exhibit,rootnode,materials["paint"])
  var scene=PackedScene.new()
  if scene.pack(rootnode)!=OK:quit(1);return
  var file=ASSETS+spec.id+".scn"
  if ResourceSaver.save(scene,file,ResourceSaver.FLAG_COMPRESS)!=OK:quit(1);return
  var bb=figure.mesh.get_aabb();var safe_radius=maxf(Vector2(bb.size.x,bb.size.z).length()*.5,Vector2(spec.w,spec.d).length()*.5)+.15
  var cell={"wing":spec.wing,"floor":spec.floor,"center":[xyz[0],xyz[2]],"path":file,"radius":snappedf(safe_radius,.01)}
  var lamps:Dictionary={"A_ware_pavilion":[[.72,2.67,.47],[.73,1.1,0]],"A_light_library":[[.6,2.84,.35],[.52,1.04,0]],"B_enamel_archive":[[.55,2.32,.36],[.49,1.49,0]]}
  if lamps.has(spec.id):
   var light:Array=lamps[spec.id];var pts=[]
   for v in light:
    var lp:Vector3=exhibit.transform*Vector3(v[0],v[1],v[2]);pts.append([lp.x,lp.y,lp.z])
   cell["lights"]=[{"p":pts[0],"target":pts[1],"color":"#ffdfaa"}]
  index.append(cell)
  rootnode.free()
 var ix_file=FileAccess.open(ASSETS+"index.json",FileAccess.WRITE);ix_file.store_string(JSON.stringify(index," "));ix_file.close()
 print("Exhibition components baked: ",index.size())
 quit()
