extends RefCounted
## The reference avatar retains her own face, rig and expressions. These cuts dress other residents.
const STUDIO_IDS: Array[int] = [2,4,5,8,11,14,15,16,18,20,23,26,28,30,32,34,36,39,41,43]
const STUDIO_CUTS: Array[String] = ["atelier","field","harbor"]
const STREET_CUTS: Array[String] = ["rugby","field","blazer","bomber"]
static func studio_cut(id:String)->String:
 var n:=id.get_slice("-",2).to_int()
 var slot:=STUDIO_IDS.find(n)
 return STUDIO_CUTS[posmod(slot,3)] if slot>=0 else ""
static func street_clothes_path(id:String)->String:
 var n:=id.get_slice("-",2).to_int()
 var slot:=n-2
 for studio_id in STUDIO_IDS:
  if studio_id<n:slot-=1
 var key:=STREET_CUTS[posmod(slot,4)]+str(posmod(floori(slot/4.),2))
 return "res://assets/v41/motion/street/"+key+".res"

static func street_groom_path(id:String)->String:
 var index:=id.get_slice("-",2).to_int()
 var key:String="groom-"+["sidepart","crop","curtains"][posmod(index,3)]
 return "res://assets/v39/people/"+key+".res"

static func street_clothes(id:String)->ArrayMesh:return load(street_clothes_path(id)) as ArrayMesh
static func street_groom(id:String)->ArrayMesh:return load(street_groom_path(id)) as ArrayMesh
