extends "res://authoring/v42/life/bake_people.gd"
## Near and clustered LOD share one rig palette. Accessories are fitted and
## skinned in metre-space; the shopkeeper's spectacles remain on her head.
const DEST:="res://assets/v43/life/"
const EDITIONS:={
	"counterlead":["barista","silver","wrap","#907568","glasses"],
	"cashiercap":["cashier","amber","baker","#574639","visor"],
	"curator":["reader","silver","beret","#786d68","glasses"],
	"courier":["visitor","amber","braid","#49372c","pack"],
	"raincoat":["linen","hazel","bucket","#553e33","satchel"],
	"ceramist":["jacket","rose","bob","#65433f","earrings"],
	"provisioner":["market","silver","crop","#8c8170","visor"],
	"stockhand":["clerk","hazel","cap","#493929","pack"],
	"weekender":["diner","rose","braid","#654033","earrings"]}
var vertex:Array[Vector3]=[]
var normals:Array[Vector3]=[]
var pigment:Array[Color]=[]
var uv1:Array[Vector2]=[]
var uv2:Array[Vector2]=[]
var triangles:Array[int]=[]
func skin_material(style:String)->Material:
	var path:=DEST+style+".res"
	var m:=load(OUT+"street.res").duplicate() as ShaderMaterial
	var palette:Texture2D=m.get_shader_parameter("pose_palette")
	m.shader=load(DEST+"residents.gdshader");m.set_shader_parameter("pose_palette",palette)
	m.set_shader_parameter("use_face_paint",true)
	var closed:=Image.load_from_file(DEST+style+"-closed.png");closed.generate_mipmaps()
	m.set_shader_parameter("closed_eyes",ImageTexture.create_from_image(closed))
	var im:=Image.load_from_file(DEST+style+".png");im.generate_mipmaps()
	m.set_shader_parameter("facial_paint",ImageTexture.create_from_image(im))
	assert(ResourceSaver.save(m,path,ResourceSaver.FLAG_COMPRESS)==OK)
	return load(path)
func mesh_vertex(p:Vector3,n:Vector3,col:Color,joint:int)->int:
	var i:=vertex.size();vertex.append(p);normals.append(n);pigment.append(col)
	uv1.append(Vector2(joint,joint));uv2.append(Vector2.ZERO);return i
func strip(rings:Array,j:int,base:Color,stripe:Color=Color.TRANSPARENT)->void:
	var start:=vertex.size()
	var n:int=rings[0].size()
	for r in rings.size():
		for i in n:
			var p:Vector3=rings[r][i]
			var left:Vector3=rings[r][(i+n-1)%n];var right:Vector3=rings[r][(i+1)%n]
			var below:Vector3=rings[maxi(0,r-1)][i];var above:Vector3=rings[mini(rings.size()-1,r+1)][i]
			var norm:Vector3=(right-left).cross(above-below).normalized()
			var col:=base
			if stripe.a>.01 and (i%9 in [1,2] or r==1):col=stripe
			mesh_vertex(p,norm,col,j)
	for r in rings.size()-1:
		for i in n:
			var a:=start+r*n+i;var b:=start+r*n+(i+1)%n;var c:=a+n;var d:=b+n
			triangles.append_array([a,c,b,b,c,d])
func tube(path:Array,radius:float,j:int,col:Color,steps:int=10)->void:
	var rings:Array=[]
	for i in path.size():
		var p:Vector3=path[i]
		var tangent:Vector3=(path[mini(path.size()-1,i+1)]-path[maxi(0,i-1)]).normalized()
		var axis:=tangent.cross(Vector3.UP).normalized()
		if axis.length_squared()<.8:axis=tangent.cross(Vector3.RIGHT).normalized()
		var second:=tangent.cross(axis).normalized();var ring:Array[Vector3]=[]
		for t in steps:
			var a:=TAU*float(t)/steps
			ring.append(p+(axis*cos(a)+second*sin(a))*radius)
		rings.append(ring)
	strip(rings,j,col)
func cap(levels:Array,center:Vector3,col:Color,stripe:Color=Color.TRANSPARENT)->void:
	var rings:Array=[]
	for h:Array in levels:
		var ring:Array[Vector3]=[]
		for s in 64:
			var a:=TAU*s/64.
			var radius:=1.+.012*sin(8.*a)
			ring.append(center+Vector3(sin(a)*float(h[1])*radius+float(h[4]),float(h[0])+float(h[5])*cos(a),cos(a)*float(h[2])*radius+float(h[3])))
		rings.append(ring)
	strip(rings,9,col,stripe)
func eyeglasses()->void:
	var metal:=Color("#876b57")
	for s:float in [-1.,1.]:
		var loop:Array=[]
		for i in 41:
			var t:=TAU*i/40.
			var x:=s*(.034+.025*cos(t));var y:=1.697+.0165*sin(t)
			loop.append(Vector3(x,y,-.110+.014*pow(absf(x)/.064,2.)))
		tube(loop,.0018,9,metal,8)
		tube([Vector3(s*.058,1.698,-.099),Vector3(s*.073,1.703,-.054),Vector3(s*.082,1.704,-.011),Vector3(s*.082,1.696,.012)],.0018,9,metal,8)
	tube([Vector3(-.010,1.698,-.110),Vector3(0,1.704,-.117),Vector3(.010,1.698,-.110)],.002,9,metal,8)
func backpack(soft:bool)->void:
	var c:=Color("#92765b") if soft else Color("#53736f")
	# Sewn bellows with softened corners and a gusset; attached to the upper back.
	var rings:Array=[]
	for level:Array in [[.98,.09,.115,.09],[1.015,.139,.151,.105],[1.07,.151,.17,.102],[1.31,.148,.153,.105],[1.37,.115,.126,.103],[1.392,.025,.055,.105]]:
		var ring:Array[Vector3]=[]
		for i in 40:
			var t:=TAU*i/40.;var si:=sin(t);var co:=cos(t)
			ring.append(Vector3(signf(si)*pow(absf(si),.65)*level[1],level[0],level[3]+signf(co)*pow(absf(co),.72)*level[2]))
		rings.append(ring)
	strip(rings,0,c)
	for sign_x:float in [-1.,1.]:
		tube([Vector3(sign_x*.105,1.315,.186),Vector3(sign_x*.137,1.461,.073),Vector3(sign_x*.151,1.49,-.023),Vector3(sign_x*.148,1.421,-.108),Vector3(sign_x*.113,1.227,-.163),Vector3(sign_x*.163,1.082,-.088)],.013,0,c.darkened(.23))
	var zipper:Array=[]
	for i in 26:
		var a:=float(i)/25.*PI;zipper.append(Vector3(cos(a)*.133,1.243+.064*sin(a),.23+.034*sin(a)))
	tube(zipper,.0035,0,Color("#d7c1a1"),7)
func fabric_trim(style:String)->void:
	var edge:=Color("#d6c1a6") if style=="wrap" else Color("#adbfbd")
	# Rolled apron ties, a pencil pocket and tailored stitching remain visible
	# from the sales aisle, without protruding into the service counter.
	for side:float in [-1.,1.]:
		var seam:Array=[]
		for i in 15:
			var t:=float(i)/14.;var x:=side*lerpf(.146,.216,t)
			seam.append(Vector3(x,lerpf(1.35,.70,t),lerpf(-.169,-.209,t)+.057*pow(absf(x)/.26,2.)-.005))
		tube(seam,.0021,0,edge,7)
		var col:=Color("#354752") if style=="wrap" else Color("#52606b")
		var c0:=Vector3(side*.032,1.430,-.101)
		var c1:=Vector3(side*.101,1.471,-.074)
		var c2:=Vector3(side*.120,1.405,-.135)
		var c3:=Vector3(side*.057,1.370,-.157)
		if side<0:quad(c0,c1,c2,c3,col,0)
		else:quad(c3,c2,c1,c0,col,0)
	var line:Array=[]
	for i in 25:
		var x:float=(i/24.-.5)*.39
		line.append(Vector3(x,1.011+.007*cos(i/24.*PI),-.212+.05*pow(x/.22,2.)))
	tube(line,.004,0,edge,8)
func wrist_accessory()->void:
	for s:float in [-1.,1.]:
		var line:Array=[]
		for i in 25:
			var t:=TAU*i/24.;line.append(Vector3(s*.090,1.652+.012*cos(t),-.008+.009*sin(t)))
		tube(line,.0018,9,Color("#c49e63"),6)
func remove_legacy_faceplates()->void:
	# v41 left stationary iris/sclera, lashes and lips as colored decal meshes
	# on the continuous sculpted face. The v43 paint/closed lids replace those
	# same marks; double layering them leaves white outer corners when blinking.
	var pigments:Dictionary={}
	for tint:String in ["e9e0cf","3b363c","728d87","2e3c40","3a272f","805956","bb8072","fff0ce","5a3f43","b77d70","c38180","875855"]:pigments[tint]=true
	var remove:=PackedByteArray();var vtx:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var colors:PackedColorArray=arrays[Mesh.ARRAY_COLOR];remove.resize(vtx.size())
	for i in vtx.size():
		var p:=vtx[i]
		if p.y>1.611 and p.y<1.733 and absf(p.x)<.082 and p.z<-.05 and pigments.has(colors[i].to_html(false)):remove[i]=1
	var src:PackedInt32Array=arrays[Mesh.ARRAY_INDEX];var kept:=PackedInt32Array()
	for i in range(0,src.size(),3):
		if remove[src[i]] and remove[src[i+1]] and remove[src[i+2]]:continue
		kept.append(src[i]);kept.append(src[i+1]);kept.append(src[i+2])
	arrays[Mesh.ARRAY_INDEX]=kept
func touch_original(info:Array)->void:
	var vs:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var cs:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
	var skin_tone:=Color("#e1b99f")
	var root_color:=Color(info[3]);var shadow:=root_color.darkened(.17)
	for i in vs.size():
		var p:=vs[i];var c:=cs[i]
		var hair:bool=p.y>1.58 and c.r<.40 and c.g<.30 and c.b<.27 and c.r-c.b<.18
		if hair:
			# Open the eye line instead of painting pupils underneath the old bangs.
			var front:=1.-smoothstep(-.091,-.023,p.z)
			var temple:=1.-smoothstep(.074,.111,absf(p.x))
			var lower:=1.-smoothstep(1.72,1.86,p.y)
			p.y+=.056*front*temple*lower
			if info[2] in ["crop","visor","wrap","baker","cap","beret","bucket"]:
				p.y-=.034*smoothstep(1.795,1.90,p.y)
			if info[2]=="bob":
				p.y-=.064*(1.-front*temple)*lower
				p.x*=1.06
			var strand:=.5+.5*sin(atan2(p.x,p.z)*34.+p.y*16.)
			c=shadow.lerp(root_color,clampf(strand*.65+(p.y-1.62)*1.25,0.,1.))
		elif p.y>1.57 and p.y<1.84 and c.r>.45 and c.g>.32 and c.b>.25 and c.r>c.g:
			var cheeks:=smoothstep(1.575,1.635,p.y)*(1.-smoothstep(1.67,1.73,p.y))
			if info[1]=="silver":
				p.x*=1.+.08*cheeks;p.z-=.002*cheeks
				c=c.lerp(skin_tone,.12)
			elif info[1]=="rose":p.x*=1.-.05*cheeks
		elif p.y>.84 and p.y<1.46 and c.g>c.r*1.06 and info[2]=="wrap":
			c=Color("#687976").lightened(.10*c.g)
		vs[i]=p;cs[i]=c
	arrays[Mesh.ARRAY_VERTEX]=vs;arrays[Mesh.ARRAY_COLOR]=cs
func bouffant(base:Color)->void:
	cap([[-.045,.017,.026,0.,0.,0.],[-.034,.042,.047,0.,0.,0.],[0.,.060,.052,0.,0.,0.],[.034,.044,.047,0.,0.,0.],[.052,.005,.009,0.,0.,0.]],Vector3(.012,1.75,.111),base,base.lightened(.09))
func costume_v43(id:String,info:Array,mat:Material)->void:
	var src:=load(OUT+info[0]+".res") as ArrayMesh
	arrays=src.surface_get_arrays(0);arrays[Mesh.ARRAY_TANGENT]=null
	remove_legacy_faceplates();touch_original(info)
	vertex.clear();normals.clear();pigment.clear();uv1.clear();uv2.clear();triangles.clear()
	var teal:=Color("#365b60")
	match info[2]:
		"wrap":
			bouffant(Color("#796c62"))
			# A narrow woven band around the upper crown, clear of the forehead.
			cap([[1.797,.125,.139,.004,0.,.008],[1.803,.126,.139,.004,0.,.008],[1.814,.124,.137,.004,0.,.008],[1.819,.122,.135,.004,0.,.008]],Vector3.ZERO,Color("#465b5c"),Color("#78918b"))
		"baker","cap","bucket","beret":
			var beret:bool=info[2]=="beret";var bucket:bool=info[2]=="bucket"
			var tint:=Color("#844f45") if beret else Color("#bba587") if bucket else teal
			var wide:=.159 if bucket else .116
			cap([[1.751,wide,wide+.014,0.,0.,.004],[1.758,wide,wide+.016,0.,0.,.004],[1.785,.117,.127,0.,0.,0.],[1.813,.150 if beret else .121,.138,0.,.016 if beret else 0.,.003],[1.852,.143 if beret else .112,.127,.003,.022 if beret else 0.,0.],[1.876,.081,.083,.004,.016,0.],[1.879,.001,.001,.007,.020,0.]],Vector3.ZERO,tint,tint.lightened(.07))
			if not (bucket or beret):
				var bill:Array=[]
				for i in 26:
					var t:=i*PI/25.;bill.append(Vector3(cos(t)*.11,1.759+.008*sin(t),-.029-.148*sin(t)))
				tube(bill,.008,9,tint)
				for i in 25:quad(Vector3(bill[i].x,1.772,-.043),bill[i],bill[i+1],Vector3(bill[i+1].x,1.772,-.043),tint,9)
		"braid":
			for i in 6:
				var s:=float(i)/5.
				cap([[-.032,.01,.01,0.,0.,0.],[-.012,.027*(1.-s*.48),.032*(1.-s*.35),0.,0.,0.],[.014,.030*(1.-s*.44),.034*(1.-s*.37),0.,.002,0.],[.034,.008,.012,0.,0.,0.]],Vector3(.022*sin(i*2.),1.754-i*.033,.112+i*.008),Color(info[3]),Color(info[3]).lightened(.08))
	if info[0] in ["barista","cashier","clerk","market"]:fabric_trim(info[2])
	if info[4]=="glasses":eyeglasses()
	if info[4] in ["pack","satchel"]:backpack(info[4]=="satchel")
	if info[4]=="earrings":wrist_accessory()
	var count:int=arrays[Mesh.ARRAY_VERTEX].size()
	arrays[Mesh.ARRAY_VERTEX].append_array(PackedVector3Array(vertex));arrays[Mesh.ARRAY_NORMAL].append_array(PackedVector3Array(normals))
	arrays[Mesh.ARRAY_COLOR].append_array(PackedColorArray(pigment));arrays[Mesh.ARRAY_TEX_UV].append_array(PackedVector2Array(uv1));arrays[Mesh.ARRAY_TEX_UV2].append_array(PackedVector2Array(uv2))
	for idx:int in triangles:arrays[Mesh.ARRAY_INDEX].append(idx+count)
	var result:=ArrayMesh.new();result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);result.surface_set_material(0,mat)
	assert(ResourceSaver.save(result,DEST+id+".res",ResourceSaver.FLAG_COMPRESS)==OK)
	var mid:=distance_mesh(.044,mat)
	assert(ResourceSaver.save(mid,DEST+id+"-mid.res",ResourceSaver.FLAG_COMPRESS)==OK)
	print("WARDROBE ",id," ",arrays[Mesh.ARRAY_INDEX].size()/3,"/",mid.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()/3)
func far_mesh(key:String,source:String)->void:
	var original:=load(source) as ArrayMesh
	arrays=original.surface_get_arrays(0);arrays[Mesh.ARRAY_TANGENT]=null
	var far:=distance_mesh(.091,original.surface_get_material(0))
	assert(ResourceSaver.save(far,DEST+key+"-far.res",ResourceSaver.FLAG_COMPRESS)==OK)
func run()->void:
	var mats:Dictionary={}
	for key:String in EDITIONS:
		var e:Array=EDITIONS[key];var variant:String=e[1]
		if not mats.has(variant):mats[variant]=skin_material(variant)
		costume_v43(key,e,mats[variant])
	for key:String in MODELS:far_mesh(key,OUT+key+".res")
	for key:String in EDITIONS:far_mesh(key,DEST+key+".res")
	quit()
