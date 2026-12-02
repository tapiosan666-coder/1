extends SceneTree
## Bake rail kits as one draw surface per landing. The matching guard collider is
## continuous between posts and has the same height/width as the finished rail.
var owner_root:=Node3D.new()
var kit:=BoxMesh.new()
var boxes:Dictionary={}
func _initialize():bake.call_deferred()
func add_piece(parts:Array,origin:Vector3,basis:Basis,size:Vector3)->void:
 parts.append(Transform3D(basis.scaled_local(size),origin))
func bake()->void:
 # Dummy RenderingServer drops MultiMesh transform buffers. Refuse the build
 # before opening or replacing an existing shippable scene.
 if DisplayServer.get_name().to_lower()=="headless" or RenderingServer.get_video_adapter_name().strip_edges().is_empty():
  push_error("Use an active graphics renderer to bake the stair rails. The destination has been preserved.")
  owner_root.free();quit(2);return
 var argv:=OS.get_cmdline_user_args();var spec:Array=JSON.parse_string(FileAccess.get_file_as_string(argv[0]));owner_root.name='StairWellLandingProtection'
 var mat:=StandardMaterial3D.new();mat.albedo_color=Color('#566566');mat.metallic=.63;mat.roughness=.36;kit.material=mat
 for core:Dictionary in spec:
  for level:Dictionary in core.landings:
   var body:=StaticBody3D.new();body.name=str(core.id)+'_'+str(level.label);owner_root.add_child(body);body.owner=owner_root
   var first:Array=level.guards[0][0];body.position=Vector3(first[0],level.y,first[1]);body.collision_layer=1;var parts:=[]
   for pair:Array in level.guards:
    var a:=Vector3(pair[0][0]-first[0],0.,pair[0][1]-first[1]);var b:=Vector3(pair[1][0]-first[0],0.,pair[1][1]-first[1]);var span:=a.distance_to(b);var u:=a.direction_to(b);var basis:=Basis(u,Vector3.UP,u.cross(Vector3.UP));var mid:Vector3=(a+b)*.5
    var dims:=Vector3(span,1.09,.06)
    if not boxes.has(dims):var shape:=BoxShape3D.new();shape.size=dims;boxes[dims]=shape
    var col:=CollisionShape3D.new();col.shape=boxes[dims];col.transform=Transform3D(basis,mid+Vector3.UP*.545);body.add_child(col);col.owner=owner_root
    add_piece(parts,mid+Vector3.UP*1.066,basis,Vector3(span,.048,.064))
    add_piece(parts,mid+Vector3.UP*.13,basis,Vector3(span,.04,.045))
    var bays:=maxi(1,ceili(span/1.25))
    for j in bays+1:
     var at:=a.lerp(b,float(j)/bays);add_piece(parts,at+Vector3.UP*.53,basis,Vector3(.042,1.06,.05))
    var pickets:=maxi(1,ceili(span/.14))
    for j in range(1,pickets):
     var at:=a.lerp(b,float(j)/pickets);add_piece(parts,at+Vector3.UP*.60,basis,Vector3(.016,.90,.018))
   var batch:=MultiMesh.new();batch.transform_format=MultiMesh.TRANSFORM_3D;batch.mesh=kit;batch.instance_count=parts.size()
   for k in parts.size():batch.set_instance_transform(k,parts[k])
   if batch.buffer.size()!=parts.size()*12:
    push_error("An active graphics renderer is required to serialize the MultiMesh transform buffer.");owner_root.free();quit(2);return
   var visible_rail:=MultiMeshInstance3D.new();visible_rail.multimesh=batch;visible_rail.name='LandingBalustrade';visible_rail.visibility_range_end=90.;visible_rail.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
   body.add_child(visible_rail);visible_rail.owner=owner_root
 var scene:=PackedScene.new();var result:=scene.pack(owner_root)
 if result==OK:result=ResourceSaver.save(scene,argv[1],ResourceSaver.FLAG_COMPRESS)
 print('GUARD_KITS ',spec.size(),' ',owner_root.get_child_count(),' ',result);owner_root.free();quit(result)
