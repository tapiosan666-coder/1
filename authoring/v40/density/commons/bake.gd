extends SceneTree
## Bake shared native fixtures, local colliders and UV plates. No runtime mesh generation.
const OUT := "res://assets/v40/density/commons/"
var mat: StandardMaterial3D
var paper: StandardMaterial3D
var jackets: StandardMaterial3D
var atlas_h: float
var available := {}
var primitives := 0
var proc_group := {}
func _initialize() -> void:
    run.call_deferred()
func read_json(path:String) -> Variant:
    return JSON.parse_string(FileAccess.get_file_as_string(path))
func child(root_node:Node,n:Node) -> void:
    root_node.add_child(n,true);n.owner=root_node
func triples(flat:Array) -> PackedVector3Array:
    var result:=PackedVector3Array();result.resize(flat.size()/3)
    for i in result.size():result[i]=Vector3(flat[i*3],flat[i*3+1],flat[i*3+2])
    return result
func press_jackets(variant:int) -> Array:
    var vertices:=PackedVector3Array();var normals:=PackedVector3Array();var uv:=PackedVector2Array();var indices:=PackedInt32Array()
    for i in 23:
        var corners:PackedVector3Array;var normal:Vector3
        if i<18:
            var x:float=-2.06+i%6*.306;var y:float=.58+floori(i/6)*.28;var z:float=.027-floori(i/6)*.25
            var h:float=.27+.04*((i%6+floori(i/6))%3)
            corners=PackedVector3Array([Vector3(x-.128,y+.002,z),Vector3(x-.128,y+h-.002,z),Vector3(x+.128,y+h-.002,z),Vector3(x+.128,y+.002,z)])
            normal=Vector3.BACK
        else:
            var j:=i-18;var x:float=.21+j*.43;var y:float=.85+(1+j%3)*.024+.031
            corners=PackedVector3Array([Vector3(x-.153,y,.205),Vector3(x-.153,y,-.225),Vector3(x+.153,y,-.225),Vector3(x+.153,y,.205)])
            normal=Vector3.UP
        var idx:=posmod(i*7+variant*3+floori(i/6),16)
        var left:float=(idx%4+.006)*.25;var right:float=(idx%4+.994)*.25
        var top:float=(floori(idx/4)+.006)*.25;var bottom:float=(floori(idx/4)+.994)*.25
        var n:=vertices.size();vertices.append_array(corners)
        for _j in 4:normals.append(normal)
        uv.append_array(PackedVector2Array([Vector2(left,bottom),Vector2(left,top),Vector2(right,top),Vector2(right,bottom)]))
        indices.append_array(PackedInt32Array([n,n+1,n+2,n,n+2,n+3]))
    var arrays:=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals
    arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_INDEX]=indices;return arrays
func bake_jacket_stock(dir:String) -> void:
    var im:=Image.load_from_file(dir+"covers.png");im.convert(Image.FORMAT_RGB8);im.generate_mipmaps()
    var tex:=PortableCompressedTexture2D.new();tex.keep_compressed_buffer=true
    tex.create_from_image(im,PortableCompressedTexture2D.COMPRESSION_MODE_S3TC)
    assert(ResourceSaver.save(tex,OUT+"jacket-art.res",ResourceSaver.FLAG_COMPRESS)==OK)
    jackets=StandardMaterial3D.new();jackets.albedo_texture=load(OUT+"jacket-art.res");jackets.roughness=.77
    jackets.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    assert(ResourceSaver.save(jackets,OUT+"jacket-stock.tres")==OK);jackets=load(OUT+"jacket-stock.tres")
func make_kit(key:String,k:Dictionary) -> void:
    var colors:=PackedColorArray();colors.resize(k.c.size()/3)
    for i in colors.size():colors[i]=Color(k.c[i*3],k.c[i*3+1],k.c[i*3+2],1.)
    var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX]=triples(k.p);arrays[Mesh.ARRAY_NORMAL]=triples(k.n);arrays[Mesh.ARRAY_COLOR]=colors
    var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    mesh.surface_set_material(0,mat);mesh.resource_name=key
    if key.begins_with("press_"):
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,press_jackets(key.get_slice("_",1).to_int()))
        mesh.surface_set_material(1,jackets)
    var path:=OUT+"forms/"+key+".res"
    assert(ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)==OK)
    available[key]=load(path)
func label_mesh(k:Array, idx:int) -> ArrayMesh:
    var x:float=k[0];var y:float=k[1];var z:float=k[2]
    var w:float=k[3];var h:float=k[4]
    var u:=float(idx%10)*.1;var v:=floorf(float(idx)/10.)/atlas_h
    # Stay inside the print border through the generated mip chain.
    var l:=(u+.0002);var r:=(u+.0998);var t:=v+.0002;var b:=v+1./atlas_h-.0002
    var verts:=PackedVector3Array([Vector3(x,y,z),Vector3(x,y+h,z),Vector3(x+w,y+h,z),Vector3(x+w,y,z)])
    var arrays:=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=verts
    arrays[Mesh.ARRAY_NORMAL]=PackedVector3Array([Vector3.BACK,Vector3.BACK,Vector3.BACK,Vector3.BACK])
    arrays[Mesh.ARRAY_TEX_UV]=PackedVector2Array([Vector2(l,b),Vector2(l,t),Vector2(r,t),Vector2(r,b)])
    arrays[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,0,2,3])
    var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    mesh.surface_set_material(0,paper);return mesh
func frame_buffer(transforms:Array) -> PackedFloat32Array:
    var out:=PackedFloat32Array();out.resize(transforms.size()*12)
    for i in transforms.size():
        var t:Transform3D=transforms[i]
        for j in 3:
            for a in 3:out[i*12+j*4+a]=t.basis[a][j]
            out[i*12+j*4+3]=t.origin[j]
    return out
func exhibits(root_node:Node3D,anchor:Transform3D,scans:Array) -> void:
    var group:={}
    for s:Array in scans:
        var key:String=s[0]
        if not group.has(key):group[key]=[]
        var local:=Transform3D(Basis(Vector3.UP,float(s[5])),Vector3(s[1],s[2],s[3]))
        var mesh:=load("res://assets/v38/library/"+key+"-0.res") as Mesh
        var aabb:=mesh.get_aabb()
        var size:float=s[4]/aabb.size[aabb.size.max_axis_index()]
        var floor_center:=aabb.get_center();floor_center.y=aabb.position.y
        local=local.scaled_local(Vector3.ONE*size).translated_local(-floor_center)
        group[key].append(local)
    for key:String in group:
        var mesh:=load("res://assets/v38/library/"+key+"-0.res") as Mesh
        var frames:Array=group[key];var node:GeometryInstance3D
        if frames.size()==1:
            var single:=MeshInstance3D.new();single.mesh=mesh;single.transform=anchor*frames[0];node=single
        else:
            var multi:=MultiMesh.new();multi.transform_format=MultiMesh.TRANSFORM_3D;multi.mesh=mesh
            multi.instance_count=frames.size();multi.buffer=frame_buffer(frames)
            var bb:AABB=frames[0]*mesh.get_aabb()
            for t:Transform3D in frames:bb=bb.merge(t*mesh.get_aabb())
            multi.custom_aabb=bb.grow(.01)
            var n:=MultiMeshInstance3D.new();n.multimesh=multi;n.transform=anchor;node=n
        node.name=key;node.visibility_range_end=43.;node.visibility_range_end_margin=2.
        child(root_node,node)
func make_scene(r:Dictionary,kits:Dictionary,ii:int)->Dictionary:
    var root_node:=Node3D.new();root_node.name="Common_"+str(r.id)
    var form:="%s_%d"%[r.fixture,posmod(int(r.seed),3)]
    var k:Dictionary=kits[form]
    var orientation:=Basis(Vector3.UP,float(r.yaw))
    var scale3:=Vector3(float(r.w)/5.80,minf(1.,float(r.h)/2.89),float(r.d)/2.20)
    var origin:=Vector3(r.x,r.ground+.001,r.z)
    var anchor:=Transform3D(orientation,origin).scaled_local(scale3)
    var n:=MeshInstance3D.new();n.mesh=available[form];n.name="Joinery";n.transform=anchor;child(root_node,n)
    var poster:=MeshInstance3D.new();poster.mesh=label_mesh(k.face,ii);poster.name="MerchantEdition";poster.transform=anchor
    poster.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;poster.visibility_range_end=58.;child(root_node,poster)
    exhibits(root_node,anchor,k.scan)
    var body:=StaticBody3D.new();body.name="Fittings";body.transform=Transform3D(orientation,origin);child(root_node,body)
    for bb:Array in k.box:
        var col:=CollisionShape3D.new();var box:=BoxShape3D.new()
        box.size=Vector3(bb[3],bb[4],bb[5])*scale3;col.shape=box;col.position=Vector3(bb[0],bb[1],bb[2])*scale3
        body.add_child(col,true);col.owner=root_node
    var path:=OUT+"zones/"+str(r.id)+".scn"
    var bundle:=PackedScene.new();assert(bundle.pack(root_node)==OK)
    assert(ResourceSaver.save(bundle,path,ResourceSaver.FLAG_COMPRESS)==OK)
    root_node.free()
    return {"wing":r.wing,"floor":r.floor,"center":[r.x,r.z],"path":path,"radius":snappedf(Vector2(r.w,r.d).length()*.5,.01)}
func run() -> void:
    var args:=OS.get_cmdline_user_args();var dir:String=args[0].trim_suffix("/")+"/"
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+"zones"))
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+"forms"))
    var sites:Array=read_json(dir+"sites.json");var kits:Dictionary=read_json(dir+"kits.json")
    atlas_h=ceilf(sites.size()/10.)
    if args.size()>1 and args[1].begins_with("site="):
        var site_id:=args[1].trim_prefix("site=");var path:=OUT+"index.json";var index:Array=read_json(path)
        paper=load(OUT+"print-stock.tres")
        for i in sites.size():
            if sites[i].id!=site_id:continue
            var key:="%s_%d"%[sites[i].fixture,posmod(int(sites[i].seed),3)]
            available[key]=load(OUT+"forms/"+key+".res")
            var entry:=make_scene(sites[i],kits,i)
            for j in index.size():
                if index[j].path==entry.path:index[j]=entry
        var file:=FileAccess.open(path,FileAccess.WRITE);file.store_string(JSON.stringify(index," "));file.close()
        print("COMMONS_SINGLE_SITE ",site_id);quit();return
    bake_jacket_stock(dir)
    if args.size()>1 and args[1]=="press":
        mat=load(OUT+"finish.tres")
        for v in 3:
            var key:="press_%d"%v;make_kit(key,kits[key])
        print("COMMONS_PRESS jackets on 16 sites");quit();return
    mat=StandardMaterial3D.new();mat.vertex_color_use_as_albedo=true
    mat.roughness=.62;mat.metallic=.075;mat.cull_mode=BaseMaterial3D.CULL_DISABLED
    assert(ResourceSaver.save(mat,OUT+"finish.tres")==OK);mat=load(OUT+"finish.tres")
    var im:=Image.load_from_file(dir+"print.png");im.convert(Image.FORMAT_RGB8);im.generate_mipmaps()
    var tex:=PortableCompressedTexture2D.new();tex.keep_compressed_buffer=true
    tex.create_from_image(im,PortableCompressedTexture2D.COMPRESSION_MODE_S3TC)
    assert(ResourceSaver.save(tex,OUT+"prints.res",ResourceSaver.FLAG_COMPRESS)==OK)
    paper=StandardMaterial3D.new();paper.albedo_texture=load(OUT+"prints.res");paper.roughness=.85;paper.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    assert(ResourceSaver.save(paper,OUT+"print-stock.tres")==OK);paper=load(OUT+"print-stock.tres")
    for form:String in kits:make_kit(form,kits[form])
    var index:=[]
    for i in sites.size():index.append(make_scene(sites[i],kits,i))
    var file:=FileAccess.open(OUT+"index.json",FileAccess.WRITE);file.store_string(JSON.stringify(index," "));file.close()
    print("COMMONS_BAKE_READY ",index.size()," sites; ",kits.size()," fixtures")
    quit()
