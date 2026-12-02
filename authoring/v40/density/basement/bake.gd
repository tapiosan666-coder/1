extends SceneTree
## Converts fabrication geometry into shared native materials and small spatial PackedScenes.
## No non-engine importer, procedural geometry or texture decoding runs during gameplay.
const DEST := "res://assets/v40/density/basement/"
var mats:={}
func _initialize()->void: call_deferred("bake")
func make_materials()->void:
 var image:=Image.load_from_file(DEST+"market-editions.png")
 image.generate_mipmaps()
 var texture:=PortableCompressedTexture2D.new()
 texture.keep_compressed_buffer=true
 texture.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
 assert(ResourceSaver.save(texture,DEST+"printed-atlas.res",ResourceSaver.FLAG_COMPRESS)==OK)
 texture=load(DEST+"printed-atlas.res")
 for m in ["print","produce","metal","stone","wood","enamel","lamp","inlay"]:
  var mat:=StandardMaterial3D.new()
  mat.vertex_color_use_as_albedo=true
  mat.vertex_color_is_srgb=true
  mat.metallic=.60 if m=="metal" else .035
  mat.roughness=.30 if m in ["metal","enamel","print"] else .59
  if m=="stone":mat.roughness=.42
  if m=="inlay":mat.roughness=.50
  if m=="print":
   mat.albedo_texture=texture
   mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
   mat.metallic=0.0;mat.roughness=1.0
   mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
  if m=="lamp":mat.emission_enabled=true;mat.emission=Color("#ffe4b9");mat.emission_energy_multiplier=2.1
  assert(ResourceSaver.save(mat,DEST+m+".tres")==OK);mats[m]=load(DEST+m+".tres")
func bake()->void:
 var argv=OS.get_cmdline_user_args();if argv.size()<1:quit(2);return
 var cells=JSON.parse_string(FileAccess.get_file_as_string(argv[0]))
 make_materials()
 var records:Array=[]
 for cell in cells:
  var cx:float=cell.c[0];var cz:float=cell.c[1]
  var id:="market_%d_%d"%[floori(cx/32.0),floori(cz/32.0)]
  var rootnode:=Node3D.new();rootnode.name=id;rootnode.position=Vector3(cx,-5.35,cz)
  var mesh:=ArrayMesh.new()
  for kind in cell.surfs:
   var s=cell.surfs[kind];var ar:=[];ar.resize(Mesh.ARRAY_MAX)
   var verts:=PackedVector3Array();var norms:=PackedVector3Array();var uvs:=PackedVector2Array();var colors:=PackedColorArray()
   for i in s.p.size():
    verts.push_back(Vector3(s.p[i][0],s.p[i][1],s.p[i][2]));norms.push_back(Vector3(s.n[i][0],s.n[i][1],s.n[i][2]))
    uvs.push_back(Vector2(s.uv[i][0],s.uv[i][1]));colors.push_back(Color.from_string(s.c[i],Color.WHITE))
   ar[Mesh.ARRAY_VERTEX]=verts;ar[Mesh.ARRAY_NORMAL]=norms;ar[Mesh.ARRAY_TEX_UV]=uvs;ar[Mesh.ARRAY_COLOR]=colors;ar[Mesh.ARRAY_INDEX]=PackedInt32Array(s.i)
   mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar);mesh.surface_set_material(mesh.get_surface_count()-1,mats[kind])
  var vis:=MeshInstance3D.new();vis.mesh=mesh;vis.name="MarketFinishes";vis.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  rootnode.add_child(vis);vis.owner=rootnode
  if not cell.solid.is_empty():
   var body:=StaticBody3D.new();body.name="ShopfrontAndRestingFixtures";rootnode.add_child(body);body.owner=rootnode
   for spec:Array in cell.solid:
    var collider:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=Vector3(spec[4],spec[5],spec[6]);collider.shape=sh
    collider.position=Vector3(spec[0],spec[1],spec[2]);collider.rotation.y=spec[3];body.add_child(collider);collider.owner=rootnode
  var scene:=PackedScene.new();var path:=DEST+id+".scn";assert(scene.pack(rootnode)==OK)
  assert(ResourceSaver.save(scene,path,ResourceSaver.FLAG_COMPRESS)==OK)
  var row={"wing":"B","floor":"B1","center":cell.c,"radius":ceilf(cell.max+.1),"path":path}
  if not cell.lights.is_empty():row.lights=cell.lights
  records.append(row);rootnode.free()
 var file:=FileAccess.open(DEST+"index.json",FileAccess.WRITE);file.store_string(JSON.stringify(records));file.close()
 print("B1 MARKET ASSEMBLIES ",records.size())
 quit()
