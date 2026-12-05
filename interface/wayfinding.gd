extends RefCounted
## Shared materials and type for the mall's player-facing wayfinding.
const INK := Color("#101e27")
const SURFACE := Color("#1a303a")
const RAISED := Color("#28454c")
const PAPER := Color("#f3f1e6")
const SECONDARY := Color("#b6ccc9")
const ROUTE := Color("#9fe0ce")
const DESTINATION := Color("#f1c685")
const EDGE := Color("#587473")

static func surface(fill:Color, padding:int=12, rule:Color=EDGE, rail:int=0)->StyleBoxFlat:
 var s:=StyleBoxFlat.new()
 s.bg_color=fill
 s.border_color=rule
 s.border_width_left=rail
 for side in [SIDE_LEFT,SIDE_RIGHT]:s.set_content_margin(side,padding)
 for side in [SIDE_TOP,SIDE_BOTTOM]:s.set_content_margin(side,roundi(padding*.7))
 return s

static func focus_line()->StyleBoxFlat:
 var s:=surface(Color.TRANSPARENT,0,DESTINATION)
 s.draw_center=false
 s.set_border_width_all(2)
 return s

static func theme(font:Font)->Theme:
 var t:=Theme.new()
 t.default_font=font
 t.default_font_size=20
 for kind in ["Button","OptionButton","CheckButton","LineEdit","ItemList","PopupMenu"]:
  t.set_color("font_color",kind,PAPER)
  t.set_stylebox("focus",kind,focus_line())
 for kind in ["Button","OptionButton","CheckButton"]:
  t.set_stylebox("normal",kind,surface(SURFACE,12,EDGE,2))
  t.set_stylebox("hover",kind,surface(RAISED,12,ROUTE,3))
  t.set_stylebox("pressed",kind,surface(RAISED,12,DESTINATION,3))
  t.set_stylebox("disabled",kind,surface(INK,12))
  t.set_color("font_disabled_color",kind,SECONDARY.darkened(.15))
 t.set_stylebox("normal","LineEdit",surface(SURFACE,12,EDGE,2))
 t.set_stylebox("panel","ItemList",surface(INK,10))
 t.set_stylebox("selected","ItemList",surface(RAISED,6,DESTINATION,3))
 t.set_stylebox("selected_focus","ItemList",surface(RAISED,6,DESTINATION,3))
 t.set_stylebox("panel","PopupMenu",surface(INK,10))
 t.set_stylebox("hover","PopupMenu",surface(RAISED,10,DESTINATION,2))
 t.set_stylebox("panel","PanelContainer",surface(INK,20,ROUTE,2))
 t.set_color("font_color","Label",PAPER)
 t.set_constant("separation","VBoxContainer",10)
 return t

static func caption(value:String, px:int, tint:Color=PAPER)->Label:
 var l:=Label.new()
 l.text=value
 l.mouse_filter=Control.MOUSE_FILTER_IGNORE
 l.add_theme_font_size_override("font_size",px)
 l.add_theme_color_override("font_color",tint)
 return l

static func line(parent:Control)->void:
 var l:=ColorRect.new()
 l.color=EDGE
 l.mouse_filter=Control.MOUSE_FILTER_IGNORE
 l.custom_minimum_size.y=1
 parent.add_child(l)

static func reveal(control:Control)->void:
 if not control.is_inside_tree():return
 control.modulate.a=.72
 control.create_tween().tween_property(control,"modulate:a",1.,.14)
