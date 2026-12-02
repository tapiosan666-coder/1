extends SceneTree
## Bake a below-grade wall/ceiling lining from the authored enclosure; each 32m cell is independently streamable.
const OUT:="res://assets/v40/density/commons/"
const F:=-5.35
const H:=-.405
var mats:={}
var buckets:={}
var hit_faces:=PackedVector3Array()
var origin:=Vector3.ZERO
var miter_a:=Vector3.ZERO
var miter_b:=Vector3.ZERO
func _initialize()->void:run.call_deferred()
func add(k:String,a:Vector3,b:Vector3,c:Vector3,n:Vector3,uv:Array) -> void:
    if (b-a).cross(c-a).length_squared()<.00000001:return
    if not buckets.has(k):buckets[k]=[PackedVector3Array(),PackedVector3Array(),PackedVector2Array()]
    var p:=[a,b,c]
    if (b-a).cross(c-a).dot(n)>0:
        p=[a,c,b];uv=[uv[0],uv[2],uv[1]]
    for i in 3:
        buckets[k][0].append(p[i]-origin);buckets[k][1].append(n);buckets[k][2].append(uv[i])
func quad(k:String,a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3,width:float,height:float) -> void:
    var uv:=[Vector2(0,height),Vector2(width,height),Vector2(width,0),Vector2(0,0)]
    add(k,a,b,c,n,[uv[0],uv[1],uv[2]]);add(k,a,c,d,n,[uv[0],uv[2],uv[3]])
func finish(key:String,col:String,texture_path:String="")->void:
    var m:=StandardMaterial3D.new();m.albedo_color=Color(col);m.roughness=.78
    if not texture_path.is_empty():
        var im:=Image.load_from_file(texture_path);im.convert(Image.FORMAT_RGB8);im.generate_mipmaps()
        var tex:=PortableCompressedTexture2D.new();tex.keep_compressed_buffer=true
        tex.create_from_image(im,PortableCompressedTexture2D.COMPRESSION_MODE_S3TC)
        var tp:=OUT+"cb1/"+key+"-grain.res";assert(ResourceSaver.save(tex,tp,ResourceSaver.FLAG_COMPRESS)==OK)
        m.albedo_texture=load(tp);m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    if key=="luminaire":
        m.emission_enabled=true;m.emission=Color("#fff2d3");m.emission_energy_multiplier=1.38
    var path:=OUT+"cb1/"+key+".tres";assert(ResourceSaver.save(m,path)==OK);mats[key]=load(path)
func band(a:Vector3,b:Vector3,n:Vector3,lo:float,hi:float,offset:float,k:String):
    var p:=a+miter_a*offset+Vector3.UP*lo;var q:=b+miter_b*offset+Vector3.UP*lo
    quad(k,p,q,q+Vector3.UP*(hi-lo),p+Vector3.UP*(hi-lo),n,a.distance_to(b)/2.4,(hi-lo)/1.2)
func cell(r:Dictionary)->Dictionary:
    var root_node:=Node3D.new();root_node.name="UndergroundGallery"
    var cx:float=r.x*32.+16;var cz:float=r.z*32.+16
    origin=Vector3(cx,F,cz);buckets={};hit_faces.clear()
    for t:Array in r.tri:
        var pts:=[];var uv:=[]
        for xy:Array in t:
            pts.append(Vector3(xy[0],H,xy[1]));uv.append(Vector2(xy[0]/1.2,xy[1]/1.2))
        add("acoustic",pts[0],pts[1],pts[2],Vector3.DOWN,uv)
    for s:Array in r.wall:
        var a:=Vector3(s[0],0.,s[1]);var b:=Vector3(s[2],0.,s[3]);var n:=Vector3(s[4],0,s[5]).normalized()
        miter_a=Vector3(s[6],0,s[7]);miter_b=Vector3(s[8],0,s[9])
        # Everything lies on the earth side of the canonical footprint. Original walking floor remains.
        band(a,b,n,F,H+.08,-.086,"limestone")
        band(a,b,n,F,F+.123,-.038,"bronze")
        band(a,b,n,F+.124,F+1.12,-.065,"limestone")
        band(a,b,n,F+1.12,F+1.147,-.044,"bronze")
        band(a,b,n,H-.24,H+.01,-.042,"warmoak")
        band(a,b,n,H-.053,H-.032,-.039,"luminaire")
        var p:=a-miter_a*.036+Vector3.UP*F-origin;var q:=b-miter_b*.036+Vector3.UP*F-origin;var up:=Vector3.UP*(H-F+.07)
        hit_faces.append_array(PackedVector3Array([p,q,q+up,p,q+up,p+up]))
    # A very acute pointed return uses an actual bevel at the end of each finish skin.
    for join:Array in r.bevel:
        var base:=Vector3(join[0],0,join[1])
        var m:=Vector3(join[2],0,join[3]);var n:=Vector3(join[4],0,join[5]);var normal:=(m+n).normalized()
        for level:Array in [[F,H+.08,-.086,"limestone"],[F,F+.123,-.038,"bronze"],[F+.124,F+1.12,-.065,"limestone"],[F+1.12,F+1.147,-.044,"bronze"],[H-.24,H+.01,-.042,"warmoak"],[H-.053,H-.032,-.039,"luminaire"]]:
            var p:=base+m*float(level[2])+Vector3.UP*float(level[0]);var q:=base+n*float(level[2])+Vector3.UP*float(level[0])
            var up:=Vector3.UP*(float(level[1])-float(level[0]))
            quad(level[3],p,q,q+up,p+up,normal,p.distance_to(q)/2.4,up.y/1.2)
            quad(level[3],p,q,q+up,p+up,-normal,p.distance_to(q)/2.4,up.y/1.2)
        var p:=base-m*.036+Vector3.UP*F-origin;var q:=base-n*.036+Vector3.UP*F-origin;var up:=Vector3.UP*(H-F+.07)
        hit_faces.append_array(PackedVector3Array([p,q,q+up,p,q+up,p+up]))
    for pos:Array in r.light:
        var a:=Vector3(pos[0]-1.22,H-.034,pos[1]-.07);var b:=a+Vector3.RIGHT*2.44;var d:=a+Vector3.BACK*.14
        quad("bronze",a,b,b+Vector3.BACK*.14,d,Vector3.DOWN,1,1)
        a+=Vector3(.035,-.006,.030);b=a+Vector3.RIGHT*2.37;d=a+Vector3.BACK*.08
        quad("luminaire",a,b,b+Vector3.BACK*.08,d,Vector3.DOWN,1,1)
    var mesh:=ArrayMesh.new()
    for k:String in buckets:
        var arr:=[];arr.resize(Mesh.ARRAY_MAX)
        arr[Mesh.ARRAY_VERTEX]=buckets[k][0];arr[Mesh.ARRAY_NORMAL]=buckets[k][1];arr[Mesh.ARRAY_TEX_UV]=buckets[k][2]
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr);mesh.surface_set_material(mesh.get_surface_count()-1,mats[k])
    var node:=MeshInstance3D.new();node.name="ConcourseFinish";node.mesh=mesh;node.position=origin
    node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;root_node.add_child(node);node.owner=root_node
    if not hit_faces.is_empty():
        var body:=StaticBody3D.new();body.name="RetainingWalls";body.position=origin;root_node.add_child(body);body.owner=root_node
        var s:=CollisionShape3D.new();var shp:=ConcavePolygonShape3D.new();shp.backface_collision=true;shp.set_faces(hit_faces)
        s.shape=shp;body.add_child(s);s.owner=root_node
    var key:="CB1_%d_%d"%[r.x,r.z];var path:=OUT+"cb1/"+key+".scn"
    var pack:=PackedScene.new();assert(pack.pack(root_node)==OK);assert(ResourceSaver.save(pack,path,ResourceSaver.FLAG_COMPRESS)==OK)
    root_node.free();return {"wing":"C","floor":"B1","center":[cx,cz],"path":path,"radius":22.69}
func run()->void:
    var dir:String=OS.get_cmdline_user_args()[0].trim_suffix("/")+"/"
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+"cb1"))
    finish("acoustic","#ffffff",dir+"ceiling-finish.png");finish("limestone","#ffffff",dir+"wall-finish.png")
    finish("bronze","#676050");finish("warmoak","#a18062");finish("luminaire","#fff5dd")
    var cells:Array=JSON.parse_string(FileAccess.get_file_as_string(dir+"cb1-sectors.json"))
    var old:Array=JSON.parse_string(FileAccess.get_file_as_string(OUT+"index.json"));var index:=[]
    for r:Dictionary in old:
        if not str(r.path).begins_with(OUT+"cb1/"):index.append(r)
    for r:Dictionary in cells:index.append(cell(r))
    var h:=FileAccess.open(OUT+"index.json",FileAccess.WRITE);h.store_string(JSON.stringify(index," "));h.close()
    print("C_B1_ENVELOPE ",cells.size()," sectors; commons index ",index.size());quit()
