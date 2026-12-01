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
 var node:Node=ClassDB.instantiate(state.get_node_type(index))
 node.name=state.get_node_name(index)
 for prop in state.get_node_property_count(index):
  node.set(state.get_node_property_name(index,prop),state.get_node_property_value(index,prop))
 for group in state.get_node_groups(index):node.add_to_group(group,true)
 if index==0:
  root=node as Node3D
  root.scene_file_path=source.resource_path
  host.add_child(node)
 else:
  var parent:Node=parents[state.get_node_path(index,true)]
  parent.add_child(node)
 parents[state.get_node_path(index)]=node
 cursor+=1
 return node

func release_state()->void:
 parents.clear()
 state=null
 source=null
