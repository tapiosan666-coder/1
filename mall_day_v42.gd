extends Node
## The existing building clock and local programmes use the same civil time.
## The three bell phrases, in-world sign and the clockwork all share one clock.
var hour_value:=12.0
var minute_of_day:=720
var second_of_minute:=0.0
var season:=-1
var day_of_year_key:=0
var timer:=0.
var evening:=0.
var night:=0.
var sky_material:ShaderMaterial
var sky_step:=Vector2i(-1,-1)
var sun:DirectionalLight3D
var game
var forced_time:Dictionary={}

func setup(owner_game)->void:
 name="MallDayV42"
 game=owner_game
 add_to_group("mall_day_clock")
 sun=game.get_node_or_null("Daylight") as DirectionalLight3D
 var environment:Environment=game.get_world_3d().environment
 if environment and environment.sky:
  sky_material=environment.sky.sky_material as ShaderMaterial
 update_time()
 var service=preload("res://counter_service_v42.gd").new()
 add_child(service)
 service.setup(game,self)

func serving_phase(offset:int)->float:
 return fposmod(minute_of_day*60.+second_of_minute+float(day_of_year_key+offset),53.)

func _process(delta:float)->void:
 timer+=delta
 if timer>=.5:
  timer=fmod(timer,.5)
  update_time()

func update_time()->void:
 var calendar:=Time.get_datetime_dict_from_system() if forced_time.is_empty() else forced_time
 minute_of_day=int(calendar.hour)*60+int(calendar.minute)
 second_of_minute=float(calendar.second)
 hour_value=(minute_of_day+second_of_minute/60.)/60.
 var month:int=calendar.month
 var current_season:=floori(posmod(month-3,12)/3.)
 if current_season!=season:
  season=current_season
  RenderingServer.global_shader_parameter_set("mall_season",float(season))
 day_of_year_key=month*32+int(calendar.day)
 evening=maxf(1.-smoothstep(5.7,8.55,hour_value),smoothstep(15.8,18.85,hour_value))
 night=maxf(1.-smoothstep(4.85,6.58,hour_value),smoothstep(18.65,20.9,hour_value))
 # Update the reflection cubemap only at a real change of light, a few times per hour.
 var step:=Vector2i(roundi(evening*12.),roundi(night*12.))
 if sky_material and step!=sky_step:
  sky_step=step
  sky_material.set_shader_parameter("evening",step.x/12.)
  sky_material.set_shader_parameter("night",step.y/12.)
 if is_instance_valid(sun):
  # Sun-cover meshes are baked for the original direction. Change the mix, not their alignment.
  sun.light_color=Color("#fff0d7").lerp(Color("#ffc8a1"),evening*.85).lerp(Color("#cedffa"),night)
  sun.light_energy=lerpf(lerpf(1.42,.72,evening),.073,night)

func clock_phase()->float:
 return float(minute_of_day%5)*60.+second_of_minute

func clock_performing()->bool:
 return clock_phase()<6.4

func programme()->String:
 if hour_value<11.: return "朝の支度"
 if hour_value<15.: return "昼の実演"
 if hour_value<18.: return "午後の展示"
 return "夕暮れのラウンジ"

func diagnostics()->Dictionary:
 return {"minute":minute_of_day,"season":season,"programme":programme(),"clock_chime":clock_performing(),"daylight_warmth":evening}
