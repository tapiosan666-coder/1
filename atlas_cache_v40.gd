extends RefCounted
## Only read immutable offline data for the exact authoring inputs used to build it.
const BASE := "res://assets/v40/atlas/"
static var manifest:Dictionary
static var verified:Dictionary
static func matches(path:String)->bool:
 if manifest.is_empty():
  if not FileAccess.file_exists(BASE+"index.json"):return false
  manifest=JSON.parse_string(FileAccess.get_file_as_string(BASE+"index.json")).get("inputs",{})
 if not manifest.has(path):return false
 if not verified.has(path):verified[path]=OS.has_feature("template") or FileAccess.get_sha256(path)==manifest[path]
 return verified[path]
static func read(file:String)->Dictionary:
 var stream:=FileAccess.open_compressed(BASE+file+".dat",FileAccess.READ,FileAccess.COMPRESSION_ZSTD)
 if stream==null:return {}
 var value=stream.get_var(false)
 return value if value is Dictionary and stream.get_error()==OK else {}
