extends SceneTree
const ASSETS:="res://assets/v41/landmarks/"
func hand(mesh_length:float,w:float,col:Color,m:Material)->ArrayMesh:
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(m)
 var pts=PackedVector2Array([Vector2(0,mesh_length),Vector2(w,mesh_length*.45),Vector2(w*.72,-.18),Vector2(-w*.72,-.18),Vector2(-w,mesh_length*.45)])
 var ix=Geometry2D.triangulate_polygon(pts)
 for j in range(0,ix.size(),3):
  for k in [2,1,0]:
   var p=pts[ix[j+k]];st.set_color(col);st.set_normal(Vector3.BACK);st.add_vertex(Vector3(p.x,p.y,0))
 return st.commit()
func three(a:Array)->Vector3:return Vector3(a[0],a[1],a[2])
func baked_lods(mesh:ArrayMesh)->Array:
 # The inherited retail importer preserves exact LOD0 vertices, UVs, normals and faces.
 # Keep conservative lower-detail levels so distant enamel edges and garden bands survive.
 var counts:Array=[]
 if not preload("res://authoring/v40retail/mesh_lods.gd").append_for_distance(mesh):return counts
 var surf:Array=mesh.get("_surfaces")
 for data:Dictionary in surf:
  var src:Array=data.get("lods",[]);var lower:Array=[];var sizes:Array=[]
  for i in range(0,src.size(),2):
   var bytes_per_index:=2 if int(data.vertex_count)<65536 else 4
   var count:=float(src[i+1].size())/bytes_per_index
   if count/float(data.index_count)<.23:continue
   lower.append(src[i]);lower.append(src[i+1]);sizes.append(roundi(count/3.))
  if lower.is_empty():data.erase("lods")
  else:data.lods=lower
  counts.append(sizes)
 mesh.clear_surfaces();mesh.set("_surfaces",surf)
 return counts
func _initialize():
 var stage=OS.get_cmdline_user_args()[0]
 var data=JSON.parse_string(FileAccess.get_file_as_string(stage.path_join("geometry.json")))
 var mats={}
 for key in ["enamel","metal","leaves"]:
  var m=StandardMaterial3D.new();m.vertex_color_use_as_albedo=true;m.vertex_color_is_srgb=true
  m.roughness=.48 if key=="metal" else .67;m.metallic=.42 if key=="metal" else .055
  if key=="leaves":
   var image=Image.load_from_file(stage.path_join("foliage.png"));image.fix_alpha_edges();image.generate_mipmaps()
   var leaf_path=ASSETS+"leaf-spray.res"
   if ResourceSaver.save(ImageTexture.create_from_image(image),leaf_path,ResourceSaver.FLAG_COMPRESS)!=OK:quit(2);return
   m.albedo_texture=load(leaf_path);m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR;m.alpha_scissor_threshold=.46;m.roughness=.91
  var mat_path=ASSETS+key+".tres"
  if ResourceSaver.save(m,mat_path)!=OK:quit(2);return
  mats[key]=load(mat_path)
 var index:Array=[];var details:Dictionary={}
 for s in data:
  var scene_root=Node3D.new();scene_root.name=s.id
  var group=Node3D.new();group.name="Architecture";scene_root.add_child(group);group.owner=scene_root
  group.position=three(s.pos);group.rotation.y=s.yaw
  var model=ArrayMesh.new()
  for surface in s.surfaces:
   var f=FileAccess.open(stage.path_join(surface[1]),FileAccess.READ);var nv=f.get_32();var ni=f.get_32()
   var data_bytes=f.get_buffer(nv*36)
   var v=PackedVector3Array();var n=PackedVector3Array();var c=PackedColorArray();var uv=PackedVector2Array()
   v.resize(nv);n.resize(nv);c.resize(nv);uv.resize(nv)
   for j in nv:
    var o=j*36;v[j]=Vector3(data_bytes.decode_float(o),data_bytes.decode_float(o+4),data_bytes.decode_float(o+8))
    n[j]=Vector3(data_bytes.decode_float(o+12),data_bytes.decode_float(o+16),data_bytes.decode_float(o+20))
    uv[j]=Vector2(data_bytes.decode_float(o+24),data_bytes.decode_float(o+28));c[j]=Color8(data_bytes[o+32],data_bytes[o+33],data_bytes[o+34])
   var arr=[];arr.resize(Mesh.ARRAY_MAX);arr[Mesh.ARRAY_VERTEX]=v;arr[Mesh.ARRAY_NORMAL]=n;arr[Mesh.ARRAY_TEX_UV]=uv;arr[Mesh.ARRAY_COLOR]=c;arr[Mesh.ARRAY_INDEX]=f.get_buffer(ni*4).to_int32_array()
   model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr);model.surface_set_material(model.get_surface_count()-1,mats[surface[0]])
  details[s.id]=baked_lods(model)
  var node=MeshInstance3D.new();node.name="Craft";node.mesh=model;group.add_child(node);node.owner=scene_root
  if not s.get("ground",[]).is_empty():
   # Only the authored planting surface and large cobbles support a player who steps off the promenade.
   var triangles:=PackedVector3Array()
   for v3 in s.ground:triangles.append(three(v3))
   var concave:=ConcavePolygonShape3D.new();concave.set_faces(triangles)
   var body:=StaticBody3D.new();body.name="GardenTerrain";var shape:=CollisionShape3D.new();shape.shape=concave
   group.add_child(body);body.owner=scene_root;body.add_child(shape);shape.owner=scene_root
  if s.clock:
   var drive=Node3D.new();drive.name="Timepiece";group.add_child(drive);drive.owner=scene_root;drive.set_script(load(ASSETS+"clock.gd"))
   var hands=[hand(1.13,.13,Color("f8d89a"),mats.enamel),hand(1.66,.085,Color("fcf2cd"),mats.enamel)]
   for side in [1,-1]:
    var face=Node3D.new();face.name="FaceFront" if side==1 else "FaceBack";drive.add_child(face);face.owner=scene_root;face.position=Vector3(0,8.15,side*.255);face.rotation.y=PI if side<0 else 0.
    for l in 2:
     var part=MeshInstance3D.new();part.name=["Hour","Minute"][l];part.mesh=hands[l];face.add_child(part);part.owner=scene_root;part.position.z=l*.018
  var pack=PackedScene.new()
  var path=ASSETS+s.id+".scn"
  if pack.pack(scene_root)!=OK or ResourceSaver.save(pack,path,ResourceSaver.FLAG_COMPRESS)!=OK:quit(2);return
  var bb:AABB=group.transform*model.get_aabb();var center=bb.get_center()
  var vertical_span=bb.size.y
  if s.notes.has("support_posts"):
   # Skyline is seen across the courtyard from 1F to RF. Keep its streaming envelope
   # visible from eye level even when the roof mesh itself lies entirely above 3F.
   vertical_span=bb.end.y-1.65
   center.y=1.65+vertical_span*.5
  index.append([path,snappedf(center.x,.01),snappedf(center.y,.01),snappedf(center.z,.01),snappedf(Vector2(bb.size.x,bb.size.z).length()*.5+.15,.01),snappedf(vertical_span*.5+.15,.01),s.reach])
  scene_root.free()
 var file=FileAccess.open(ASSETS+"index.json",FileAccess.WRITE);file.store_string(JSON.stringify(index));file.close()
 var detail_file=FileAccess.open(stage.path_join("baked-lods.json"),FileAccess.WRITE);detail_file.store_string(JSON.stringify(details));detail_file.close()
 print("Native architectural landmarks: ",index.size());quit()
