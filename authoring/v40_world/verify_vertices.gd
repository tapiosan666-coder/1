extends SceneTree
func _initialize()->void:
 var args:=OS.get_cmdline_user_args()
 var records:Array=JSON.parse_string(FileAccess.get_file_as_string(args[0]))
 var context:=HashingContext.new();context.start(HashingContext.HASH_SHA256)
 var sampled:=0
 for record:Array in records:
  var mesh:=load(record[0]) as ArrayMesh
  for r in record[1]:
   var arrays:Array=mesh.surface_get_arrays(int(r[1]))
   var indexed:bool=arrays[Mesh.ARRAY_INDEX]!=null
   var n:int=arrays[Mesh.ARRAY_INDEX].size() if indexed else arrays[Mesh.ARRAY_VERTEX].size()
   for i in range(0,n,maxi(1,n/64)):
    var ix:int=arrays[Mesh.ARRAY_INDEX][i] if indexed else i
    var tuple:Array=[]
    for k:int in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]:
     if arrays[k]!=null:tuple.append(arrays[k][ix])
    if arrays[Mesh.ARRAY_TANGENT]!=null:tuple.append(arrays[Mesh.ARRAY_TANGENT].slice(ix*4,ix*4+4))
    context.update(var_to_bytes(tuple));sampled+=1
 print("SEMANTIC_VERTEX_CHECK ",sampled," ",context.finish().hex_encode());quit()
