extends "res://authoring/v42/commons/bake.gd"
## Adds a self-contained row to the same spatial catalogue as the other concourse assemblies.
const GIFTS:=OUT+"gifts/"
func run()->void:
 var dir:=OS.get_cmdline_user_args()[0]
 var input:Dictionary=json(dir.path_join("gifts.json"))
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(GIFTS))
 var paper_image:=Image.load_from_file(dir.path_join("gift-prints.png"));paper_image.generate_mipmaps()
 var paper_texture:=PortableCompressedTexture2D.new();paper_texture.keep_compressed_buffer=true
 paper_texture.create_from_image(paper_image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
 var tx:=GIFTS+"printer.res"
 if ResourceSaver.save(paper_texture,tx,ResourceSaver.FLAG_COMPRESS)!=OK:quit(1);return
 for kind:String in ["enamel","metal","lamp","print"]:mats[kind]=load(OUT+kind+".tres")
 var paper:=StandardMaterial3D.new();paper.albedo_texture=load(tx);paper.roughness=.69;paper.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 if ResourceSaver.save(paper,GIFTS+"paper.tres")!=OK:quit(1);return
 mats["gprint"]=load(GIFTS+"paper.tres")
 var index:Array=json(OUT+"index.json").filter(func(e):return not str(e[0]).begins_with(GIFTS))
 var cells:Dictionary={};var bounds_by_key:Dictionary={}
 for s:Dictionary in input.sites:
  var k:String=s.model
  var mesh:=ArrayMesh.new();mesh.resource_name=k
  for surf:Array in input.kits[k].surfaces:surface(mesh,dir,surf)
  Lod.append_for_distance(mesh)
  var model_path:=GIFTS+k+".res"
  if ResourceSaver.save(mesh,model_path,ResourceSaver.FLAG_COMPRESS)!=OK:quit(1);return
  var key:="%d_%d"%[floori(s.p[0]/32.),floori(s.p[2]/32.)]
  if not cells.has(key):
   cells[key]=Node3D.new();cells[key].name="GiftAtelier_"+key
  var root_node:Node3D=cells[key]
  var n:=Node3D.new();n.name=s.id;n.position=xyz(s.p);n.rotation.y=s.yaw;attach(root_node,root_node,n)
  var vis:=MeshInstance3D.new();vis.name="Merchandising";vis.mesh=load(model_path);attach(root_node,n,vis)
  var new_bounds:AABB=n.transform*vis.get_aabb()
  bounds_by_key[key]=new_bounds if not bounds_by_key.has(key) else bounds_by_key[key].merge(new_bounds)
  var body:=StaticBody3D.new();body.name="Casework";attach(root_node,n,body)
  for hit:Array in input.kits[k].colliders:
   var c:=CollisionShape3D.new();c.name="Cabinet";var sh:=BoxShape3D.new();sh.size=Vector3(hit[3],hit[4],hit[5]);c.shape=sh;c.position=xyz(hit);attach(root_node,body,c)
  var lamp:=SpotLight3D.new();lamp.name="ShelfWash";lamp.position=Vector3(0,2.645,.44);lamp.rotation.x=deg_to_rad(-86.)
  lamp.spot_angle=58.;lamp.spot_range=3.15;lamp.light_color=Color("#ffdfb3");lamp.light_energy=.64;lamp.shadow_enabled=false
  lamp.distance_fade_enabled=true;lamp.distance_fade_begin=13.;lamp.distance_fade_length=6.;attach(root_node,n,lamp)
 for key:String in cells:
  var cell:Node3D=cells[key];var pack:=PackedScene.new()
  var path:=GIFTS+"C_B1_"+key+".scn"
  if pack.pack(cell)!=OK or ResourceSaver.save(pack,path,ResourceSaver.FLAG_COMPRESS)!=OK:quit(1);return
  var b:AABB=bounds_by_key[key];var p:=b.get_center()
  index.append([path,p.x,p.y,p.z,Vector2(b.size.x,b.size.z).length()*.5+.26,b.size.y*.5+.15,12.0]);cell.free()
 var dst:=FileAccess.open(OUT+"index.json",FileAccess.WRITE);dst.store_string(JSON.stringify(index));dst.close()
 print("GIFT_ATELIER ",input.sites.size()," counters in ",cells.size()," district cells")
 quit()
