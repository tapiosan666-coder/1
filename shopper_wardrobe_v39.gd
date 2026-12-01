extends RefCounted
## The reference avatar retains her own face, rig and expressions. These cuts dress other residents.
const STUDIO_IDS: Array[int] = [2,4,5,8,11,14,15,16,18,20,23,26,28,30,32,34,36,39,41,43]
const STUDIO_CUTS: Array[String] = ["atelier","field","harbor"]
const STREET_CUTS: Array[String] = ["rugby","field","blazer","bomber"]
static var mesh_cache:Dictionary={}
static func studio_cut(id:String)->String:
 var n:=id.get_slice("-",2).to_int()
 var slot:=STUDIO_IDS.find(n)
 return STUDIO_CUTS[posmod(slot,3)] if slot>=0 else ""
static func street_clothes(id:String)->ArrayMesh:
 var n:=id.get_slice("-",2).to_int()
 var slot:=n-2
 for studio_id in STUDIO_IDS:
  if studio_id<n:slot-=1
 var key:=STREET_CUTS[posmod(slot,4)]+str(posmod(floori(slot/4.),2))
 if not mesh_cache.has(key):
  mesh_cache[key]=load("res://assets/v39/people/"+key+".res") as ArrayMesh
 return mesh_cache[key]

static func street_groom(id:String)->ArrayMesh:
 var index:=id.get_slice("-",2).to_int()
 var key:String="groom-"+["sidepart","crop","curtains"][posmod(index,3)]
 if not mesh_cache.has(key):
  mesh_cache[key]=load("res://assets/v39/people/"+key+".res") as ArrayMesh
 return mesh_cache[key]
