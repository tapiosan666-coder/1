extends RefCounted

## Static export cells have native nodes and resource references. Replaying the
## packed scene one node at a time avoids adding hundreds of bodies or render
## instances in one uninterruptible PackedScene.instantiate()/add_child() call.
var state: SceneState
var source: PackedScene
var root: Node3D
var parents: Dictionary={}
var cursor:=0
var count:=0
var flatten_into_host:=false
var live_branches:Array=[]
var filter_cursor:=-1
var staging:Node3D
var definition:Dictionary
var before_usec:int
var attach_usec:=0

func start(scene:PackedScene,d:Dictionary)->void:
 source=scene
 state=scene.get_state()
 count=state.get_node_count()
 definition=d
 before_usec=Time.get_ticks_usec()

func append_one(host:Node3D)->Node:
 var index:=cursor
 var parent:Node=host if index==0 else parents.get(state.get_node_path(index,true))
 if parent==null:return native_fallback(host,index)
 var prototype:=state.get_node_instance(index)
 var type:=state.get_node_type(index)
 var node:Node
 if prototype!=null:
  node=prototype.instantiate()
 elif not type.is_empty():
  node=ClassDB.instantiate(type)
 else:
  # Descendant overrides of a nested instance have no new node type.
  node=parent.get_node_or_null(NodePath(state.get_node_name(index)))
 if node==null:
  return native_fallback(host,index)
 node.name=state.get_node_name(index)
 for prop in state.get_node_property_count(index):
  node.set(state.get_node_property_name(index,prop),state.get_node_property_value(index,prop))
 for group in state.get_node_groups(index):
  if not node.is_in_group(group):node.add_to_group(group,true)
 if index==0:
  root=node as Node3D
  root.scene_file_path=source.resource_path
 if node.get_parent()==null:parent.add_child(node)
 parents[state.get_node_path(index)]=node
 cursor+=1
 return node

## Imported inherited scenes may override a subnode created by the instance's
## own script. For an unsupported node path, switch this cell to native
## construction exactly once; never retry the same cursor on every frame.
func native_fallback(host:Node3D,index:int)->Node:
 push_warning("Native scene fallback for %s at %s"%[source.resource_path,state.get_node_path(index)])
 var native:=source.instantiate() as Node3D
 assert(native!=null)
 if flatten_into_host:
  for child:Node in parents.values():
   if is_instance_valid(child) and child.get_parent()==host:child.free()
  for child:Node in native.get_children():
   child.owner=null
   native.remove_child(child)
   host.add_child(child)
  native.free()
  root=host
 else:
  if is_instance_valid(root):root.free()
  root=native
  host.add_child(root)
 cursor=count
 return root

func release_state()->void:
 parents.clear()
 state=null
 source=null
