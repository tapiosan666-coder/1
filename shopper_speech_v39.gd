extends Node3D
## A single nearby voice for the ambient cast; it never reads identity or scan state.
const LINES = {
 "conversation":["さっきのお店、良かったね。","帰りに食品も見ていこう。","このあと、どこで休もうか。"],
 "information":["現在地はここ。次はどっちかな。","帰りの道も見ておこう。"],
 "browsing":["どちらの色にしようかな。","もう少し見てから決めよう。","これ、手に取るといい感じ。"],
 "seated":["少し休んでから行こう。","ここなら待ち合わせにいいね。"],
 "event":["次のブースも見ていこう。","このあとのステージも楽しみ。"],
 "walking":["次のお店はあっちかな。","今日はゆっくり見て回ろう。","良い香りがしてきたね。"]
}
var owner_cast:Node3D
var panel:Node3D
var label:Label3D
var current:CharacterBody3D
var until_refresh:=0.
var visits:Dictionary={}
var previous_id:=""
func setup(manager:Node3D, font:Font)->void:
 owner_cast=manager
 panel=Node3D.new()
 add_child(panel)
 var backing:=MeshInstance3D.new()
 var quad:=QuadMesh.new()
 quad.size=Vector2(1.28,.237)
 var mat:=StandardMaterial3D.new()
 mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 mat.albedo_color=Color("#273c3d")
 quad.material=mat
 backing.mesh=quad
 backing.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 panel.add_child(backing)
 label=Label3D.new()
 label.font=font
 label.font_size=36
 label.pixel_size=.0016
 label.outline_size=0
 label.position.z=.006
 label.modulate=Color("#f6f1df")
 label.double_sided=false
 panel.add_child(label)
 panel.hide()
func hide_speech()->void:
 current=null
 if panel!=null:panel.hide()
func _physics_process(dt:float)->void:
 if owner_cast==null:return
 var game=owner_cast.game
 if game==null or not is_instance_valid(game.player) or not game.player.is_inside_tree() or not owner_cast.enabled or owner_cast.frozen or game.mode!="interactive" or game.ui!=null and game.ui.overlay!="":
  hide_speech()
  return
 if "field_kit" in game and game.field_kit!=null and game.field_kit.speech!=null and game.field_kit.speech.visible:
  hide_speech()
  return
 var cam:=get_viewport().get_camera_3d()
 if cam==null or not cam.is_inside_tree():
  hide_speech()
  return
 until_refresh-=dt
 if until_refresh<=0.:
  until_refresh=.20
  var nearest:CharacterBody3D
  var best:=3.8
  for actor in owner_cast.actors:
   if not is_instance_valid(actor) or not actor.is_inside_tree() or not actor.is_visible_in_tree() or not actor.enabled:continue
   var distance:float=game.player.global_position.distance_to(actor.global_position)
   if distance>=best or distance<.52:continue
   var head=actor.global_position+Vector3.UP*(1.2 if actor.seated_weight>.5 else 1.52)
   var to_head:Vector3=head-cam.global_position
   if -cam.global_basis.z.dot(to_head.normalized())<.53:continue
   var ray:=PhysicsRayQueryParameters3D.create(cam.global_position,head,1,[game.player.get_rid(),actor.get_rid()])
   if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():continue
   nearest=actor;best=distance
  current=nearest
  if current==null:
   previous_id=""
   panel.hide()
   return
  var id:String=str(current.record.id)
  if id!=previous_id:
   var role:String="walking" if str(current.record.role)=="event" and str(current.activity)=="waiting" else str(current.record.role)
   var phrases:Array=LINES.get(role,LINES.walking)
   var visit:int=int(visits.get(id,0))
   label.text=phrases[posmod(id.hash()+visit,phrases.size())]
   visits[id]=visit+1
   previous_id=id
 if is_instance_valid(current) and current.is_inside_tree() and current.is_visible_in_tree() and panel.is_inside_tree():
  panel.global_position=current.global_position+Vector3.UP*lerpf(2.03,1.61,current.seated_weight)
  panel.global_basis=cam.global_basis
  panel.show()
 else:hide_speech()
