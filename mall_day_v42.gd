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
var sun:DirectionalLight3D
var game
var forced_time:Dictionary={}

func setup(owner_game)->void:
 name="MallDayV42"
 game=owner_game
 add_to_group("mall_day_clock")
 sun=game.get_node_or_null("Daylight") as DirectionalLight3D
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
 evening=maxf(1.-smoothstep(6.,9.,hour_value),smoothstep(15.5,19.6,hour_value))
 if is_instance_valid(sun):
  # Sun-cover meshes are baked for the original direction. Change the mix, not their alignment.
  sun.light_color=Color("#fff1d9").lerp(Color("#ffceaa"),evening*.78)
  sun.light_energy=lerpf(1.45,1.04,evening)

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
