extends "res://authoring/v37/bake_districts.gd"
## Compile the building's actual footprints and soffits into shareable room sets.
const V38 := "res://assets/v38/"
const DATA := "res://source/v38/"
var prototypes:Dictionary={}
var batches:Dictionary={}
var specs:Dictionary={}
var bodies:Dictionary={}
var palette:Dictionary={}
var lamps:Array=[]
var ledger:Dictionary={}
var meshes_saved:Dictionary={}
var unit_cube:=BoxMesh.new()
var overhead:Dictionary={}
var return_count:Dictionary={}
var shop:Dictionary
var zone:Node3D
var anchor:Transform3D
var scope:String
var flavor:int
var stage:int
const FRUIT := ["food_apple_01","food_lime_01","food_avocado_01","food_pears_asian_01"]
const CHAIRS := ["modern_arm_chair_01","mid_century_lounge_chair","dining_chair_02"]
func family(category:String)->String:
 match category:
  "book":return "library"
  "stationery":return "press"
  "apparel":return "atelier"
  "shoes":return "footwear"
  "sports":return "sport"
  "music":return "music"
  "toy":return "play"
  "pharmacy":return "pharmacy"
  "food":return "produce"
  "beauty","accessories","optics":return "cosmetics"
  "electronics","mobile","service":return "digital"
  "arcade","cinema":return "arcade"
  "cafe","restaurant":return "bar"
 return "gallery"

func unpack_meshes(root_node:Node3D,prior:Transform3D,pieces:Array,key:String) -> void:
 var frame:=prior*root_node.transform
 if root_node is MeshInstance3D:
  var m:Mesh=root_node.mesh.duplicate(false)
  for surface in m.get_surface_count():
   var finish:Material=m.surface_get_material(surface)
   if finish is StandardMaterial3D and finish.albedo_texture:
    var albedo:String=finish.albedo_texture.resource_path
    if albedo.contains("wood_floor-color") or albedo.contains("editions."):
     var common:StandardMaterial3D=finish.duplicate()
     var file:="wood_floor-color.webp" if albedo.contains("wood_floor-color") else "editions.jpg"
     for edition:String in ["arcade","service","device"]:
      if albedo.contains(edition+"-editions"):file=edition+"-editions.jpg"
     common.albedo_texture=load(V38+"surfaces/"+file)
     m.surface_set_material(surface,common)
  var path:=V38+"library/"+key+"-%d.res"%pieces.size()
  # External mesh references keep the cell payload small across the campus.
  if ResourceSaver.save(m,path,ResourceSaver.FLAG_COMPRESS)!=OK:push_error(path)
  var external:Mesh=load(path)
  pieces.append([external,frame])
 for n in root_node.get_children():
  if n is Node3D:unpack_meshes(n,frame,pieces,key)

func asset(key:String,pose:Transform3D,reach:float) -> void:
 if not prototypes.has(key):
  var folder:="models" if specs.has(key) else "millwork"
  var model:PackedScene=load(V38+folder+"/"+key+".glb")
  var root_node:Node3D=model.instantiate()
  var pieces:Array=[]
  unpack_meshes(root_node,Transform3D.IDENTITY,pieces,key)
  root_node.free()
  prototypes[key]=pieces
 for part:Array in prototypes[key]:
  var bucket:=str(zone.name)+"/"+key+"/"+str(part[0].resource_path)+"/"+str(reach)
  if not batches.has(bucket):batches[bucket]=[zone,part[0],reach,[]]
  batches[bucket][3].append(anchor*pose*part[1])

func physical(frame:Transform3D,center:Vector3,size:Vector3) -> void:
 var k:String=str(zone.name)
 if not bodies.has(k):
  var body:=StaticBody3D.new()
  body.name="ShopFittings"
  child(zone,body)
  bodies[k]=body
 var s:=CollisionShape3D.new()
 s.transform=anchor*frame*Transform3D(Basis.IDENTITY,center)
 s.shape=solid(size)
 bodies[k].add_child(s)
 s.owner=zone

func scan(key:String,where:Vector3,length:float,yaw:float=0.0,collides:bool=false) -> void:
 var pose:=Transform3D(Basis(Vector3.UP,yaw),where)
 var size:=Vector3.ONE*length
 asset(key,pose.scaled_local(size),29. if length<.8 else 66.)
 if collides:
  var dim:Vector3=specs[key]*length
  # Allow the overhang of leaves and upholstered arms above the plinth.
  dim*=Vector3(.85,.90,.85)
  physical(pose,Vector3.UP*(dim.y*.5),dim)
 ledger[shop.id].photographic_instances+=1

func stock(which:String,variant:int,local:Transform3D,scale_v:Vector3) -> void:
 var saved:=anchor
 anchor=anchor*local.scaled_local(scale_v)
 match which:
  "produce":
   for j in 3:
    var key:String=FRUIT[(j+variant+flavor)%4]
    var h:=.69+.10*((j+variant)%2)
    for ix in 4:
     for iz in 3:
      var p:=Vector3((j-1)*.99+(ix-1.5)*.19,h+.002,(iz-1)*.202+.022*sin(float(ix+j)))
      scan(key,p,.138+.025*((ix+iz+flavor)%3),ix*1.1+iz)
  "deli":
   for j in 5:
    var key:String=["carrot_cake","strawberry_chocolate_cake","long_life_food"][(j+variant)%3]
    scan(key,Vector3((j-2)*.53,.737,.071),.39, .14*j)
  "bar","awning":
   scan("carrot_cake" if variant%2 else "strawberry_chocolate_cake",Vector3(.58,.987,.232),.34,.37)
  "cookshop":
   for j in 4:
    var key:String=["brass_pan_01","carved_wooden_plate","wooden_bowl_01","ceramic_vase_01"][(j+variant)%4]
    scan(key,Vector3((j-1.5)*.71,.929,.032),.39 if j!=3 else .33,.2*j)
  "sport":
   for j in 6:
    var key:String=["american_football","baseball_01","football"][(j+variant)%3]
    var size:float=.115 if key=="baseball_01" else .275
    scan(key,Vector3((j%3-1)*.98,.64+floori(j/3.)*.77,.04),size,.4*j)
  "play":
   for j in 3:
    var h:float=[.58,.80,.68][(j+variant)%3]+.066
    var key:String=["rubber_duck_toy","gamepad","football"][(j+variant)%3]
    for k in 2:scan(key,Vector3((j-1)*.99+(k-.5)*.34,h,.076),.215+.035*k,k*.36)
  "music":
   scan("portable_cassette_player",Vector3(1.10,.96,.203),.30,.08)
  "library":
   for k in 4:
    for j in 3:
     var x:float=-1.04+j*.97+.039*((j+k+variant)%2)
     scan("book_encyclopedia_set_01",Vector3(x,.249+.452*k,-.058),.58+.07*((j+k)%2),PI if (j+k)%3==0 else 0.)
  "gallery":
   var garden:bool=shop.category=="garden"
   for k in 4:
    for j in 5:
     var key:String
     match shop.category:
      "garden":key=["potted_plant_01","potted_plant_04"][(j+variant)%2]
      "toy":key=["gamepad","book_encyclopedia_set_01","portable_cassette_player"][(j+k+variant)%3]
      "furniture":key=["ceramic_vase_01","desk_lamp_arm_01","ceramic_vase_03"][(j+k+variant)%3]
      _:key=["ceramic_vase_03","ceramic_vase_01","book_encyclopedia_set_01","ceramic_vase_01","desk_lamp_arm_01"][(j+k+variant)%5]
     scan(key,Vector3((j-2)*.53,.290+k*.44,.027),.29+.050*((j+variant+k)%3),.34*(k-j))
  "digital":
   for j in 3:
    var key:String=["gamepad","portable_cassette_player","gamepad"][(j+variant)%3]
    if shop.category=="music":key="portable_cassette_player"
    scan(key,Vector3((j-1)*.99-.12,.962,.047),.245+.02*j,-.23+.11*j)
  "atelier":
   scan("fishermans_hat",Vector3(1.02,.70,.135),.205,.18)
 anchor=saved

func fixture(kind:String,variant:int,at:Vector3,turn:float,w:float,d:float,h:float=1.,goods:bool=true)->void:
 var local:=Transform3D(Basis(Vector3.UP,turn),at)
 var scales:=Vector3(w/3.1,h,d/.99)
 asset(kind+"-"+str(variant),local.scaled_local(scales),61.)
 if goods:stock(kind,variant,local,scales)
 var height:float={"bar":1.53,"produce":.85,"atelier":1.98,"footwear":1.88,"digital":1.61,"cosmetics":1.52,"arcade":2.12}.get(kind,2.06)
 physical(local,Vector3(0,height*h*.5,0),Vector3(w*.983,height*h,d*.92))

func narrow(s:Dictionary,heights:Array)->void:
 for i in s.sites.size():
  if heights[i]==null:continue
  var site:Array=s.sites[i]
  locate(s,site,heights[i])
  var kind:=family(s.category)
  if kind=="bar" and s.floor=="RF":kind="awning"
  if kind=="produce" and (i+flavor)%3==1:kind="deli"
  if kind=="library" and i%3==2:kind="press"
  if kind=="gallery" and s.category=="home" and (i+flavor)%2==0:kind="cookshop"
  fixture(kind,int(site[5]),Vector3.ZERO,0.,site[3],site[4])
  ledger[s.id].existing_bays+=1

func locate(s:Dictionary,site:Array,height:float)->void:
 shop=s
 flavor=int(s.seed)%17
 var p:=Vector3(site[0],height+.004,site[1])
 zone=holder(Vector3(p.x,s.y,p.z),s.floor)
 anchor=Transform3D(Basis(Vector3.UP,site[2]),p-zone.position)

func salon(s:Dictionary,site:Array,i:int,height:float)->void:
 locate(s,site,height)
 var w:=float(site[3]);var d:=float(site[4]);var v:=int(site[5])
 var kind:=family(s.category)
 var rear:=-d*.5+.52
 var chair:String=CHAIRS[(v+flavor)%3]
 var furnishing:bool=s.category in ["cafe","restaurant","furniture","service","cinema"]
 if s.category=="home" and (i+flavor)%3==1:kind="cookshop"
 if kind=="library" and i%3==1:kind="press"
 if furnishing or (kind=="library" and i%3==0):
  if s.wing=="C" and furnishing and w>3.6 and i%3==0:
   scan("outdoor_table_chair_set_01",Vector3(-w*.10,0,0),minf(d-.2,2.65),-.12,true)
   scan("potted_plant_04",Vector3(w*.35,0,-d*.29),.81,v*.9,true)
  elif w>=3.7:
   if s.category=="furniture" or i%3==1:scan("sofa_02",Vector3(-w*.19,0,rear+.09),minf(w*.52,2.45),0.,true)
   else:
    for side:float in [-1.,1.]:scan(chair,Vector3(side*w*.20,0,rear+.09),.92,-PI+side*.32,true)
   scan("modern_coffee_table_01",Vector3(-w*.09,0,.26),1.12,.06,true)
   scan("mid_century_lounge_chair",Vector3(w*.30,0,d*.26),.86,PI*.74,true)
   scan("ceramic_vase_03",Vector3(-w*.07,1.12*specs.modern_coffee_table_01.y+.001,.23),.24,.07)
  else:
   scan(chair,Vector3(-w*.25,0,-.33),.86,-2.8,true)
   scan("modern_coffee_table_01",Vector3(w*.16,0,.24),.74,0.,true)
   scan("potted_plant_01",Vector3(w*.32,0,rear-.09),.65,.1,true)
 elif kind=="produce":
  fixture("produce",v,Vector3(0,0,rear),0.,w-.25,.96)
  if w>3.6:
   fixture("deli" if i%2==0 else "produce",(v+1)%3,Vector3(-w*.16,0,d*.28),PI,w*.62,.78)
 elif kind in ["atelier","footwear","sport"]:
  fixture(kind,v,Vector3(0,0,rear),0.,w-.26,.89)
  if w>3.6:
   scan("modern_arm_chair_01",Vector3(w*.29,0,d*.26),.87,PI*.70,true)
   if i%3==0:scan("potted_plant_04",Vector3(-w*.28,0,d*.25),.96,.62,true)
 elif kind=="digital" or kind=="arcade":
  fixture(kind,v,Vector3(0,0,rear),0.,w-.27,.90)
  if w>3.6 and i%2==0:scan("mid_century_lounge_chair",Vector3(-w*.26,0,d*.23),.82,.28,true)
 else:
  fixture(kind,v,Vector3(0,0,rear),0.,w-.29,.93)
  if w>3.6 and i%2==0:
   if kind=="library":scan(chair,Vector3(w*.28,0,d*.26),.89,PI*.76,true)
   else:fixture("gallery",(v+1)%3,Vector3(w*.12,0,d*.28),PI,w*.54,.69,.62)
 ledger[s.id].room_sets+=1

func paint(key:String)->StandardMaterial3D:
 if palette.has(key):return palette[key]
 var m:=StandardMaterial3D.new()
 var swatches:={"warm":"ad8050","ash":"b39671","brass":"b39462","shadow":"424846","steel":"687478","shell":"c5c5bc","opal":"ffe0b3","cool":"ebf4ed"}
 m.albedo_color=Color(swatches[key])
 m.roughness=.45 if key in ["brass","steel"] else .77
 if key in ["brass","steel"]:m.metallic=.56
 if key in ["warm","ash"]:
  m.albedo_texture=load(V38+"surfaces/wood_floor-color.webp")
  m.uv1_scale=Vector3(1.2,.21,1)
 if key in ["opal","cool"]:
  m.emission_enabled=true;m.emission=m.albedo_color;m.emission_energy_multiplier=2.1
 var path:=V38+"library/"+key+".tres"
 ResourceSaver.save(m,path)
 palette[key]=load(path)
 return palette[key]

func beam(p:Vector3,span:Vector3,finish:String)->void:
 var name_key:=str(zone.name)+"/"+finish
 if not overhead.has(name_key):
  var st:=SurfaceTool.new()
  st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(paint(finish))
  overhead[name_key]=[zone,st]
 var local:=Transform3D(Basis.IDENTITY.scaled(span),p)
 overhead[name_key][1].append_from(unit_cube,0,anchor*local)

func ceiling(s:Dictionary,r:Array,y:float)->void:
 locate(s,r,y-.004)
 var w:=float(r[3]);var d:=float(r[4]);var v:=int(r[5])
 var metal:String="shadow" if s.floor=="B1" or s.wing=="C" else "brass"
 # The slab itself closes the coffers; all rails end at the measured underside.
 if s.floor=="B1" or s.wing=="C":
  for side:float in [-1.,1.]:
   var x:=w*side*.355
   beam(Vector3(x,-.105,0),Vector3(.10,.21,d*.98),metal)
   beam(Vector3(x,-.226,d*.10),Vector3(.049,.031,d*.67),"cool")
  for j in 3:
   beam(Vector3(0,-.068,(j-1)*d*.39),Vector3(w*.87,.136,.077),"steel")
 elif s.wing=="B" or s.category in ["book","furniture","restaurant"]:
  for j in 7:
   var x:=(j-3)*w*.118
   var depth:=.13+.11*cos(float(j-3)*.43)
   beam(Vector3(x,-depth*.5,0),Vector3(.071,depth,d*.96),"warm" if v%2==0 else "ash")
  for side:float in [-1.,1.]:
   beam(Vector3(side*w*.418,-.084,0),Vector3(.045,.168,d*.86),"shadow")
   beam(Vector3(side*w*.418,-.178,0),Vector3(.032,.021,d*.79),"opal")
 else:
  for side:float in [-1.,1.]:
   beam(Vector3(side*w*.432,-.091,0),Vector3(.23,.182,d*.92),"shell")
   beam(Vector3(side*w*.413,-.185,0),Vector3(.032,.015,d*.86),"opal")
   beam(Vector3(0,-.093,d*.45*side),Vector3(w*.84,.186,.18),"shell")
  beam(Vector3(0,-.058,0),Vector3(w*.41,.116,.095),metal)
  for j in 3:beam(Vector3((j-1)*w*.144,-.129,0),Vector3(.14,.073,.14),"cool")
 # Narrow return-air grille across the end of a service bay.
 if v%3==0:
  for j in 4:beam(Vector3(0,-.036,-d*.33+j*.062),Vector3(w*.26,.075,.029),"shadow")
 lamps.append([r[0],snappedf(y-.26,.001),r[1],0 if s.floor=="B1" else (1 if s.wing=="B" else 2)])
 ledger[s.id].ceiling_bays+=1

func walls(stores:Dictionary)->void:
 for row:Array in read_json(source+"wall-bays.json"):
  var s:Dictionary=stores[row[0]]
  var n:=Vector3(row[3][0],0,row[3][1]).normalized()
  var p:=Vector3(row[2][0],row[2][1]+.63,row[2][2])+n*.145
  locate(s,[p.x,p.z,atan2(n.x,n.z)],p.y)
  var f:=family(s.category)
  fixture(f,(int(row[1])+flavor)%3,Vector3.ZERO,0.,1.55,.28,.80,f in ["gallery","library"])
  ledger[s.id].wall_collections+=1

func curved_rail(points:PackedVector3Array,width:float,deep:float,finish:String)->void:
 for i in range(1,points.size()):
  var a:=points[i-1];var b:=points[i];var delta:=b-a
  var previous:=anchor
  var direction:=delta.normalized()
  var cross_axis:=Vector3.UP.cross(direction).normalized()
  var normal:=direction.cross(cross_axis).normalized()
  anchor=anchor*Transform3D(Basis(cross_axis,normal,direction),(a+b)*.5)
  beam(Vector3.ZERO,Vector3(width,deep,delta.length()+.009),finish)
  anchor=previous

func gallery_vaults()->void:
 var machines:Array=read_json("res://assets/v30/world/context.json").manifest.escalators
 var installed:=0
 for r:Array in read_json(DATA+"public-support.json"):
  var p:=Vector3(r[3],r[9],r[4]);var unsafe:=false
  for e:Dictionary in machines:
   if r[2]<float(e.low_y)-.25 or r[2]>float(e.high_y)+.25:continue
   var c:=Vector2(e.c[0],e.c[2]);var walk:=Vector2(e.u[0],e.u[1])*(float(e.run_m)*.5+2.)
   if Geometry2D.get_closest_point_to_segment(Vector2(p.x,p.z),c-walk,c+walk).distance_to(Vector2(p.x,p.z))<5.1:unsafe=true;break
  if unsafe:continue
  var w:=float(r[6]);var d:=float(r[7]);var v:=int(r[8])
  zone=holder(Vector3(p.x,r[2],p.z),r[1])
  anchor=Transform3D(Basis(Vector3.UP,r[5]),p-zone.position)
  if r[1]=="B1":
   for side:float in [-1.,1.]:
    beam(Vector3(side*w*.395,-.10,0),Vector3(.15,.20,d),"steel")
    beam(Vector3(side*w*.395,-.217,0),Vector3(.074,.033,d*.88),"cool")
   for j in 3:beam(Vector3(0,-.055,(j-1)*d*.38),Vector3(w*.89,.11,.10),"shadow")
  elif r[0]=="A":
   # Splayed, illuminated coffers. The side coves run above the shop window line.
   for side:float in [-1.,1.]:
    var points:=PackedVector3Array()
    for j in 9:
     var t:=float(j)/8.;points.append(Vector3(side*(w*.445-.16*sin(PI*t)),-.24-.10*sin(PI*t),d*(t-.5)))
    curved_rail(points,.165,.14,"brass")
    for i in points.size():points[i]+=Vector3(-side*.051,-.083,0)
    curved_rail(points,.036,.023,"opal")
    for vv:float in [-.44,.44]:beam(Vector3(side*w*.435,-.12,d*vv),Vector3(.065,.24,.07),"steel")
   for j in 3:beam(Vector3(0,-.06,(j-1)*d*.37),Vector3(w*.87,.12,.065),"shell")
  elif r[0]=="B":
   # A shallow, suspended laminated barrel vault. The two ends meet the existing slab.
   for j in 5:
    var z:=(j-2)*d*.208
    var arc:=PackedVector3Array()
    for k in 9:
     var t:=float(k)/8.;arc.append(Vector3((t-.5)*w*.94,-.175-.22*sin(PI*t),z+.13*sin(PI*t)))
    curved_rail(arc,.082,.115,"ash" if j%2 else "warm")
    if j in [0,4]:
     for k in arc.size():arc[k].y-=.072
     curved_rail(arc,.039,.023,"opal")
   for side:float in [-1.,1.]:beam(Vector3(side*w*.46,-.08,0),Vector3(.072,.16,d*.92),"steel")
  else:
   for side:float in [-1.,1.]:
    beam(Vector3(side*w*.435,-.10,0),Vector3(.105,.20,d),"steel")
   for j in 6:beam(Vector3(0,-.175,(j-2.5)*d*.163),Vector3(w*.94,.09,.14),"ash")
   beam(Vector3(0,-.23,d*.25),Vector3(w*.69,.026,.046),"cool")
  if v in [1,3] and w>4. and r[1]!="B1":
   # Photographic pendant is hung by its actual top, with its diffuser above the public clear height.
   var pendant:String="modern_ceiling_lamp_01"
   var h:=.64 if r[0]=="A" else .51
   var spot:=Vector3(0,-h-.08,d*.05)
   beam(Vector3(0,-.045,d*.05),Vector3(.035,.09,.035),"steel")
   asset(pendant,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*h),spot),51.)
  lamps.append([r[3],p.y-.45,r[4],1 if r[0]=="B" else 2]);installed+=1
 return_count["public_ceiling_bays"]=installed

func storefront_piers(stores:Dictionary)->void:
 var used:Dictionary={}
 for row:Array in read_json(DATA+"front-support.json"):
  var s:Dictionary=stores[row[0]];var xyz:Array=row[1];var n:=Vector3(row[2][0],0.,row[2][1])
  var p:=Vector3(xyz[0],xyz[1],xyz[2]);var k:=str(Vector3i((p*2).round()))
  if used.has(k):continue
  used[k]=true
  var w:=float(row[3])-.06;var side:=float(row[4])
  zone=holder(Vector3(p.x,s.y,p.z),s.floor)
  anchor=Transform3D(Basis(Vector3.UP.cross(n),Vector3.UP,n),p-zone.position)
  var mood:String="brass" if s.wing=="A" else ("warm" if s.wing=="B" else "ash")
  beam(Vector3(0,0,.012),Vector3(w,2.83,.024),"shadow")
  var count:=6 if w>1. else 3
  for j in count:
   var x:=((float(j)+.5)/count-.5)*w
   var depth:=.031+.021*(.5+.5*cos(float(j)/count*PI))
   beam(Vector3(x,0,.021+depth*.5),Vector3(w/count-.021,2.76,depth),mood)
  beam(Vector3(w*.499*side,.06,.046),Vector3(.018,2.63,.022),"opal" if s.wing!="C" else "brass")
  beam(Vector3(0,-1.37,.033),Vector3(w,.065,.066),"steel")
  ledger[s.id]["entrance_piers"]=int(ledger[s.id].get("entrance_piers",0))+1
 return_count["surveyed_shopfront_piers"]=used.size()

func planted_landscape()->void:
 # These coordinates are in surveyed in-ground planting islands, not customer pavement.
 for xy:Array in read_json(DATA+"courtyard-trees.json"):
  var p:=Vector3(xy[0],.005,xy[1])
  zone=holder(p,"1F");anchor=Transform3D(Basis.IDENTITY,p-zone.position)
  asset("tree_small_02",Transform3D(Basis(Vector3.UP,p.x).scaled_local(Vector3.ONE*4.5),Vector3.ZERO),83.)
 for r:Array in read_json(DATA+"greenbelt.json"):
  var p:=Vector3(r[0],r[4],r[1])
  zone=holder(Vector3(p.x,0,p.z),"1F");anchor=Transform3D(Basis.IDENTITY,p-zone.position)
  physical(Transform3D.IDENTITY,Vector3(0,1.02,0),Vector3(.20,2.04,.20))
 var roof:Dictionary=read_json("res://source/v14/roof-planting.json")
 for bed:Dictionary in roof.raised_beds:
  if not bed.whole_support or bed.id=="BRF-GARDEN-2-BED-4":continue
  var p:=Vector3(bed.p[0],float(roof.soil_surface_m),bed.p[2])
  zone=holder(Vector3(p.x,bed.p[1],p.z),"RF");anchor=Transform3D(Basis.IDENTITY,p-zone.position)
  var height:=1.08
  asset("tree_small_02",Transform3D(Basis(Vector3.UP,str(bed.id).hash()%6).scaled_local(Vector3.ONE*height),Vector3.ZERO),43.)

func write_data(file:String,data:Variant)->void:
 var f:=FileAccess.open(DATA+file,FileAccess.WRITE);f.store_string(JSON.stringify(data));f.close()

func _initialize()->void:
 if DisplayServer.get_name()=="headless":
  push_error("Run with a real rendering driver to serialise MultiMesh instance transforms.");quit(2);return
 for folder:String in ["library","districts"]:DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(V38+folder))
 unit_cube.size=Vector3.ONE
 var stores:Array=read_json(source+"departments.json")
 var old:Dictionary=read_json(source+"support.json")
 var ok:Dictionary=read_json(DATA+"support.json")
 for m:Dictionary in read_json(DATA+"models.json"):
  var xyz:Array=m.normalized_godot
  specs[m.id]=Vector3(xyz[0],xyz[1],xyz[2])
 var brands:Dictionary={};var thresholds:Dictionary={};var designs:Dictionary={};var registry:Dictionary={}
 for row in read_json("res://source/v17/brands.json"):brands[row.store_id]=row
 for row in read_json("res://source/v36/thresholds.json"):thresholds[row.id]=row
 for row in read_json(DATA+"room-plan.json"):designs[row.id]=row
 for i in stores.size():
  var s:Dictionary=stores[i];registry[s.id]=s
  ledger[s.id]={"wing":s.wing,"floor":s.floor,"category":s.category,"existing_bays":0,"room_sets":0,"ceiling_bays":0,"wall_collections":0,"photographic_instances":0}
  add_blade(s,brands[s.id],i);portal(s,brands[s.id],i);add_ribbon(s,thresholds.get(s.id,{}))
  narrow(s,old[s.id])
  var design:Dictionary=designs[s.id]
  for j in design.suites.size():
   if ok[s.id].suites[j]!=null:salon(s,design.suites[j],j,ok[s.id].suites[j])
  for j in design.ceiling.size():
   if ok[s.id].ceiling[j]!=null:ceiling(s,design.ceiling[j],ok[s.id].ceiling[j])
 storefront_piers(registry)
 gallery_vaults()
 walls(registry)
 planted_landscape()
 var rest:Array=read_json(DATA+"seating-support.json")
 for r:Array in rest:
  var p:=Vector3(r[3],float(r[10])+.002,r[4])
  zone=holder(Vector3(p.x,r[2],p.z),r[1]);anchor=Transform3D(Basis(Vector3.UP,r[5]),p-zone.position)
  var v:int=["A","B","C"].find(r[0])
  asset("civic-"+str(v),Transform3D.IDENTITY,67.)
  physical(Transform3D.IDENTITY,Vector3(-.52,.375,0),Vector3(2.54,.75,.74))
  physical(Transform3D.IDENTITY,Vector3(1.04,.25,0),Vector3(.61,.50,.64))
  var plant:="potted_plant_04" if (int(r[8])%2==0) else "potted_plant_01"
  var table_height:float=[.608,.49,.465][v]
  var scale_v:=.60 if v==0 else .68
  var plant_at:=Vector3(1.04,table_height,0)
  asset(plant,Transform3D(Basis(Vector3.UP,r[8]).scaled_local(Vector3.ONE*scale_v),plant_at),45.)
 return_count["public_resting_bays"]=rest.size()
 install_paving()
 for pair:Array in floor_meshes.values():
  var node:=MeshInstance3D.new();node.mesh=pair[0].commit();node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  node.visibility_range_end=55.;child(pair[1],node)
 for item:Array in overhead.values():
  var node:=MeshInstance3D.new();node.mesh=item[1].commit()
  node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;node.visibility_range_end=74.
  child(item[0],node)
 for item:Array in batches.values():
  var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=item[1];mm.instance_count=item[3].size()
  var bounds:AABB=item[3][0]*item[1].get_aabb()
  for i in item[3].size():
   var frame:Transform3D=item[3][i]
   mm.set_instance_transform(i,frame)
   bounds=bounds.merge(frame*item[1].get_aabb())
  mm.custom_aabb=bounds.grow(.05)
  if mm.buffer.size()!=12*mm.instance_count:
   push_error("Renderer discarded instance data");quit(3);return
  var node:=MultiMeshInstance3D.new();node.multimesh=mm;node.visibility_range_end=item[2];node.visibility_range_end_margin=2.
  # The exterior sun needs real silhouettes in open-air and roof areas. Interior product
  # shelves receive ceiling lights and contact occlusion, and skip the second sun draw.
  var sky_exposed:bool=item[0].position.z < -142. or str(item[0].name).begins_with("District_RF") or item[1].resource_path.contains("tree_small")
  node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sky_exposed and item[2]>=45. else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  child(item[0],node)
 for key:String in cells:
  var root_node:Node3D=cells[key]
  for n in root_node.get_children():
   if n is Decal:n.albedo_mix=.33
  var packed:=PackedScene.new()
  if packed.pack(root_node)!=OK or ResourceSaver.save(packed,V38+"districts/"+key+".scn",ResourceSaver.FLAG_COMPRESS)!=OK:quit(2);return
  root_node.free()
 write_data("commons.json",return_count);write_data("cells.json",positions);write_data("lighting.json",lamps);write_data("production.json",ledger)
 print("V38_READY shops=",ledger.size()," districts=",positions.size()," batches=",batches.size()," lights=",lamps.size()," models=",prototypes.size())
 quit()
