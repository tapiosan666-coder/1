extends SceneTree
## Bake the established shopper skeleton into one GPU-skinned mesh and a texture shared by the whole population.
var verts:=PackedVector3Array()
var normals:=PackedVector3Array()
var colors:=PackedColorArray()
var weights:=PackedVector2Array()
var bones:=PackedVector2Array()
var faces:=PackedInt32Array()
func _initialize()->void:call_deferred("run")
func run()->void:
 var dest:String=OS.get_cmdline_user_args()[0]
 var a=load("res://shopper_actor_v20.gd").new()
 root.add_child(a);a.setup(null,{"id":"echo","style":0,"scale":1.,"p":[0,0,0],"role":"waiting","floor":"1F","wing":"A","yaw":0.,"phase":0.,"speed":1.})
 a.set_physics_process(false)
 var rig:Skeleton3D=a.rig
 rig.reset_bone_poses()
 rig.force_update_all_bone_transforms()
 await process_frame
 if "--poses-only" in OS.get_cmdline_user_args():
  bake_poses(a,rig,dest)
  a.free();quit();return
 var face_palette={"Skin":"c9a48e","Lip":"a77970","Hair":"3b302f","Ink":"443941","EyeWhite":"dfded3","Iris":"665749"}
 for n:MeshInstance3D in a.visual.find_children("*","MeshInstance3D",true,false):
  var attached:=n.get_parent() as BoneAttachment3D
  var rigid:int=attached.bone_idx if attached else -1
  var t:Transform3D=rig.global_transform.affine_inverse()*n.global_transform
  for s in n.mesh.get_surface_count():
   var ar:Array=n.mesh.surface_get_arrays(s);var skinned:bool=ar[Mesh.ARRAY_BONES]!=null
   var vs:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var offset:int=verts.size()
   for i in vs.size():
    var v:Vector3=vs[i];var norm:Vector3=ar[Mesh.ARRAY_NORMAL][i]
    var color:Color;var mask:=0.;var pigment:=0.
    var primary:=maxi(0,rigid);var secondary:=primary;var w2:=0.
    if skinned:
     var stride:int=ar[Mesh.ARRAY_BONES].size()/vs.size()
     var w0:float=-1.;var w1:float=0.
     for j in stride:
      var w:float=ar[Mesh.ARRAY_WEIGHTS][i*stride+j]
      var bone:int=ar[Mesh.ARRAY_BONES][i*stride+j]
      if n.skin and n.skin.get_bind_count()>bone:
       var mapped:int=n.skin.get_bind_bone(bone)
       if mapped<0:mapped=rig.find_bone(n.skin.get_bind_name(bone))
       if mapped>=0:bone=mapped
      if w>w0:w1=w0;secondary=primary;w0=w;primary=bone
      elif w>w1:w1=w;secondary=bone
     w2=maxf(0,w1)/maxf(.001,w0+maxf(0,w1))
     color=ar[Mesh.ARRAY_COLOR][i]
     var channel:int=roundi(ar[Mesh.ARRAY_TEX_UV2][i].x)
     mask=1. if channel==0 else .33 if channel==1 else 0.
     if channel==0:color=Color("d6d5cf")
     elif channel==1:color=Color("6d7173")
     elif channel==2:color=Color("c9a48e");pigment=1.
    else:
     v=t*v;norm=(t.basis*norm).normalized()
     var named:=n.get_active_material(s).resource_name
     color=Color(face_palette.get(named,"c9a48e"));pigment=1. if named=="Skin" else 2. if named=="Hair" else 0.
    color.a=mask;verts.append(v);normals.append(norm);colors.append(color)
    weights.append(Vector2(w2,pigment));bones.append(Vector2(primary,secondary))
   if ar[Mesh.ARRAY_INDEX]!=null:
    for j in ar[Mesh.ARRAY_INDEX]:faces.append(offset+j)
   else:
    for j in vs.size():faces.append(offset+j)
 var ar:Array=[];ar.resize(Mesh.ARRAY_MAX);ar[Mesh.ARRAY_VERTEX]=verts;ar[Mesh.ARRAY_NORMAL]=normals;ar[Mesh.ARRAY_COLOR]=colors;ar[Mesh.ARRAY_TEX_UV]=bones;ar[Mesh.ARRAY_TEX_UV2]=weights;ar[Mesh.ARRAY_INDEX]=faces
 var staging:=ImporterMesh.new();staging.add_surface(Mesh.PRIMITIVE_TRIANGLES,ar)
 staging.generate_lods(35.,65.,[])
 var mesh:=staging.get_mesh();var code:=ResourceSaver.save(mesh,dest+"/pedestrian.res",ResourceSaver.FLAG_COMPRESS)
 var levels=staging.get_surface_lod_count(0)
 if levels>0:
  var chosen:=staging.get_surface_lod_indices(0,levels-1)
  for k in levels:
   var lod:=staging.get_surface_lod_indices(0,k)
   if lod.size()/3<850:chosen=lod;break
  ar[Mesh.ARRAY_INDEX]=chosen;var distant:=ArrayMesh.new();distant.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar);ResourceSaver.save(distant,dest+"/pedestrian-far.res",ResourceSaver.FLAG_COMPRESS)
 bake_poses(a,rig,dest)
 print("IDENTITY_MESH vertex/tri/lod ",verts.size()," ",faces.size()/3," ",levels," result ",code)
 a.queue_free();await process_frame;quit()

func bake_poses(a,rig:Skeleton3D,dest:String)->void:
 var img:=Image.create(36,80,false,Image.FORMAT_RGBAH)
 for clip in 5:
  for sample in 16:
   var phase:float=float(sample)/16.;var sec:=phase*TAU
   a.clock=sec;a.gait_phase=phase;a.pending_pose_dt=.13;a.activity_time=sec
   a.record.role=["waiting","walking","browsing","conversation","waiting"][clip]
   a.pivot_phase=phase;a.pivot_weight=1. if clip==4 else 0.
   a.motion_weight=1. if clip==1 else 0.
   a.pose(sec,clip==1);rig.force_update_all_bone_transforms()
   for bone in rig.get_bone_count():
    var mat:=rig.get_bone_global_pose(bone)*rig.get_bone_global_rest(bone).affine_inverse()
    for j in 3:img.set_pixel(bone*3+j,clip*16+sample,Color(mat.basis.x[j],mat.basis.y[j],mat.basis.z[j],mat.origin[j]))
 var image_data:=FileAccess.open(dest+"/gait.json",FileAccess.WRITE);image_data.store_string(JSON.stringify({"width":36,"height":80,"rgba_half":Marshalls.raw_to_base64(img.get_data())}));image_data.close()
