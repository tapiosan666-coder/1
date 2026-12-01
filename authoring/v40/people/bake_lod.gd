extends SceneTree
## Offline LOD bake. Source geometry, bone rest transforms, costume and motion are those of each authored shopper.
const SAMPLES := 12
const CLIPS := ["Idle","Walk","Browse","SitIdle","SitDown","StandUp","Conversation","Pivot"]
var dest:String
var families := {}
var images := {}
var stats := {}
var studio_costumes := {}
func _initialize()->void:call_deferred("run")
func run()->void:
 dest=OS.get_cmdline_user_args()[0]
 DirAccess.make_dir_recursive_absolute(dest)
 var poses_only:bool="--poses-only" in OS.get_cmdline_user_args()
 var records:Array=JSON.parse_string(FileAccess.get_file_as_string("res://source/v19/shoppers.json")).people
 for original:Dictionary in records:
  var d:=original.duplicate(true)
  d.erase("seat_body");d.erase("seat_cycle");d.erase("browse_cycle");d.p=[0,0,0];d.yaw=0.;d.role="waiting"
  var actor=load("res://shopper_actor_v20.gd").new()
  root.add_child(actor);actor.setup(null,d);actor.set_physics_process(false)
  actor.rig.reset_bone_poses();actor.rig.force_update_all_bone_transforms()
  await process_frame
  var family:String="reference" if actor.female!=null else "studio" if actor.studio_visual!=null else "street"
  if poses_only:
   if not families.has(family):
    bake_clips(actor,family);families[family]=true
   actor.free()
   if families.size()==3:break
   continue
  var reuse:String=studio_costumes.get(actor.studio_cut,"") if family=="studio" else ""
  if reuse.is_empty():
   bake_mesh(actor,family)
   if family=="studio":studio_costumes[actor.studio_cut]=str(d.id)
  else:
   var original_mesh:Dictionary=stats[reuse]
   stats[d.id]=profile_for(actor,family,original_mesh.triangles,original_mesh.source_triangles)
   stats[d.id].mesh=reuse
  if not families.has(family):
   bake_clips(actor,family)
   families[family]=true
  actor.free()
 if poses_only:quit();return
 print("BAKED ",stats.size()," shoppers, ",families.keys())
 var f:=FileAccess.open(dest+"/profiles.json",FileAccess.WRITE);f.store_string(JSON.stringify(stats));f.close()
 quit()
func source_image(tex:Texture2D)->Image:
 if tex==null:return null
 var key:=tex.resource_path
 if not images.has(key):
  var im:Image
  if FileAccess.file_exists(key) and key.get_extension().to_lower() in ["png","jpg","jpeg","webp"]:im=Image.load_from_file(key)
  if im==null:im=tex.get_image()
  if im!=null and not im.is_empty():
   if im.is_compressed():im.decompress()
   im.resize(64,64);images[key]=im
  else:images[key]=null
 return images[key]
func mesh_color(mat:Material)->Array:
 var color:=Color.WHITE
 var tex:Texture2D
 var vc:=false
 if mat is StandardMaterial3D:
  color=mat.albedo_color;tex=mat.albedo_texture;vc=mat.vertex_color_use_as_albedo
 elif mat is ShaderMaterial:
  var p:Variant=mat.get_shader_parameter("tint")
  if p is Color:color=p
  tex=mat.get_shader_parameter("base_texture")
  if mat.get_shader_parameter("recolor")==true:tex=null
 return [color,source_image(tex),vc]
func bake_mesh(actor,family:String)->void:
 var rig:Skeleton3D=actor.rig
 var points:=PackedVector3Array();var norms:=PackedVector3Array();var pigment:=PackedColorArray()
 var joints:=PackedVector2Array();var weights:=PackedVector2Array();var idx:=PackedInt32Array()
 var full_triangles:=0
 for n:MeshInstance3D in actor.visual.find_children("*","MeshInstance3D",true,false):
  if n.mesh==null or not n.is_visible_in_tree():continue
  var parent:=n.get_parent()
  var rigid:=0
  while parent!=null and parent!=actor:
   if parent is BoneAttachment3D:
    rigid=maxi(0,rig.find_bone(parent.bone_name));break
   parent=parent.get_parent()
  var transform:=rig.global_transform.affine_inverse()*n.global_transform
  var bind_map:=PackedInt32Array();var bind_xf:Array[Transform3D]=[]
  if n.skin:
   for b in n.skin.get_bind_count():
    var bone:=n.skin.get_bind_bone(b)
    if bone<0:bone=rig.find_bone(n.skin.get_bind_name(b))
    bone=maxi(0,bone)
    bind_map.append(bone);bind_xf.append(rig.get_bone_global_rest(bone)*n.skin.get_bind_pose(b))
  for s in n.mesh.get_surface_count():
   var ar:=n.mesh.surface_get_arrays(s)
   var vs:PackedVector3Array=ar[Mesh.ARRAY_VERTEX]
   var ns:PackedVector3Array=ar[Mesh.ARRAY_NORMAL]
   var material:=mesh_color(n.get_active_material(s))
   var mat_color:Color=material[0];var im:Image=material[1];var use_vc:bool=material[2] and ar[Mesh.ARRAY_COLOR]!=null
   var uv:PackedVector2Array=ar[Mesh.ARRAY_TEX_UV] if ar[Mesh.ARRAY_TEX_UV]!=null else PackedVector2Array()
   var bone_count:=int(ar[Mesh.ARRAY_BONES].size()/vs.size()) if ar[Mesh.ARRAY_BONES]!=null else 0
   # Topology-aware simplification keeps clothing draped over the original body.
   # Triangles retain source indices, UV samples and weights, even at material seams.
   var ix:PackedInt32Array=ar[Mesh.ARRAY_INDEX] if ar[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
   if ix.is_empty():
    ix.resize(vs.size())
    for k in vs.size():ix[k]=k
   full_triangles+=int(ix.size()/3)
   if ix.size()>270 and str(n.name).to_lower()!="hair":
    var source:Array=[];source.resize(Mesh.ARRAY_MAX)
    source[Mesh.ARRAY_VERTEX]=vs;source[Mesh.ARRAY_NORMAL]=ns;source[Mesh.ARRAY_INDEX]=ix
    var optimizer:=ImporterMesh.new()
    optimizer.add_surface(Mesh.PRIMITIVE_TRIANGLES,source)
    optimizer.generate_lods(38.,75.,[])
    var target:=maxi(100,roundi(ix.size()*.11))
    for level in optimizer.get_surface_lod_count(0):
     var reduced:=optimizer.get_surface_lod_indices(0,level)
     if reduced.size()<ix.size():ix=reduced
     if ix.size()<=target:break
   # Individual authored hair cards collapse poorly under edge-only simplification.
   # Weld within 8 mm on this rigid surface to retain the outer hairstyle.
   if str(n.name).to_lower()=="hair":
    var cells:Dictionary={}
    var remap:=PackedInt32Array();remap.resize(vs.size())
    for k in vs.size():
     var key:=Vector3i((vs[k]/.008).round())
     if not cells.has(key):cells[key]=k
     remap[k]=cells[key]
    var welded:=PackedInt32Array()
    for t in range(0,ix.size(),3):
     var x:=remap[ix[t]];var y:=remap[ix[t+1]];var z:=remap[ix[t+2]]
     if x!=y and y!=z and z!=x:welded.append(x);welded.append(y);welded.append(z)
    ix=welded
   var local:Dictionary={}
   for i in ix:
    if local.has(i):idx.append(local[i]);continue
    var v:=vs[i];var normal:=ns[i];var primary:=rigid;var secondary:=rigid;var w2:=0.
    if bone_count>0:
     var w0:=-1.;var w1:=0.;var first_bind:=0
     for j in bone_count:
      var bind:int=ar[Mesh.ARRAY_BONES][i*bone_count+j]
      var bone:int=bind_map[bind] if bind<bind_map.size() else bind
      var w:float=ar[Mesh.ARRAY_WEIGHTS][i*bone_count+j]
      if w>w0:w1=w0;secondary=primary;w0=w;primary=bone;first_bind=bind
      elif w>w1:w1=w;secondary=bone
     if first_bind<bind_xf.size():v=bind_xf[first_bind]*v;normal=(bind_xf[first_bind].basis*normal).normalized()
     w2=maxf(0.,w1)/maxf(.001,w0+maxf(0.,w1))
    else:v=transform*v;normal=(transform.basis*normal).normalized()
    var color:=mat_color
    if im!=null and not uv.is_empty():
     var xy:=(uv[i].posmod(1.)*Vector2(im.get_size())).floor()
     var sample_color:=im.get_pixelv(Vector2i(xy));color*=sample_color
    if use_vc:color*=ar[Mesh.ARRAY_COLOR][i]
    color.a=1.
    local[i]=points.size();idx.append(points.size())
    points.append(v);norms.append(normal);pigment.append(color);joints.append(Vector2(primary,secondary));weights.append(Vector2(w2,0.))
 var ar:Array=[];ar.resize(Mesh.ARRAY_MAX);ar[Mesh.ARRAY_VERTEX]=points;ar[Mesh.ARRAY_NORMAL]=norms;ar[Mesh.ARRAY_COLOR]=pigment
 ar[Mesh.ARRAY_TEX_UV]=joints;ar[Mesh.ARRAY_TEX_UV2]=weights;ar[Mesh.ARRAY_INDEX]=idx
 var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar)
 # Use the original rigid rest transform as a post-skin mesh transform; it includes scene orientation and per-person scale.
 var profile:=profile_for(actor,family,int(idx.size()/3),full_triangles)
 stats[actor.record.id]=profile
 var code:=ResourceSaver.save(mesh,dest+"/"+str(actor.record.id)+".res",ResourceSaver.FLAG_COMPRESS)
 print("MESH ",actor.record.id," ",family," ",profile.triangles," / ",full_triangles," bounds ",mesh.get_aabb()," save ",code)
func profile_for(actor,family:String,count:int,source:int)->Dictionary:
 var xf:Transform3D=actor.global_transform.affine_inverse()*actor.rig.global_transform
 return {"family":family,"basis":[v3(xf.basis.x),v3(xf.basis.y),v3(xf.basis.z)],"origin":v3(xf.origin),"triangles":count,"source_triangles":source,"scale":actor.visual.scale.y}
func v3(v:Vector3)->Array:return [v.x,v.y,v.z]
func bake_clips(a,family:String)->void:
 var rig:Skeleton3D=a.rig
 var img:=Image.create(rig.get_bone_count()*3,SAMPLES*CLIPS.size(),false,Image.FORMAT_RGBAH)
 var dur:Array=[]
 for clip in CLIPS:
  var player:AnimationPlayer=a.female.animation if a.female else a.studio_visual.animation if a.studio_visual else null
  var anim:String="Idle" if clip=="Conversation" else clip
  var length:float=player.get_animation(anim).length if player and player.has_animation(anim) else 1.35 if clip in ["SitDown","StandUp"] else 4.
  dur.append(length)
  for sample in SAMPLES:
   var phase:float=sample/float(SAMPLES-1 if clip in ["SitDown","StandUp"] else SAMPLES);var t:=phase*length
   if player!=null:
    player.stop();player.play(anim,0.);player.seek(t,true);player.advance(0.)
   else:
    a.pivot_phase=phase;a.pivot_weight=1. if clip=="Pivot" else 0.
    a.clock=t;a.gait_phase=phase;a.pending_pose_dt=.10;a.record.role={"Walk":"walking","Browse":"browsing","SitIdle":"seated","Conversation":"conversation"}.get(clip,"waiting")
    a.motion_weight=1. if clip=="Walk" else 0.
    if clip in ["SitDown","StandUp"]:
     a.mode_force="sit_down" if clip=="SitDown" else "stand_up";a.clock=t
    else:a.mode_force=""
    a.pose(t,clip=="Walk")
   rig.force_update_all_bone_transforms()
   for b in rig.get_bone_count():
    var mat:=rig.get_bone_global_pose(b)*rig.get_bone_global_rest(b).affine_inverse()
    for j in 3:img.set_pixel(b*3+j,CLIPS.find(clip)*SAMPLES+sample,Color(mat.basis.x[j],mat.basis.y[j],mat.basis.z[j],mat.origin[j]))
 ResourceSaver.save(img,dest+"/"+family+"-pose.res",ResourceSaver.FLAG_COMPRESS)
 var f:=FileAccess.open(dest+"/"+family+".json",FileAccess.WRITE);f.store_string(JSON.stringify({"dur":dur}));f.close()
