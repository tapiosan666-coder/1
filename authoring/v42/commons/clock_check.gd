extends SceneTree
## Reload the packed real workshop cell, including all moving resources.
func _initialize()->void:call_deferred("run")
func run()->void:
 var scene:PackedScene=load("res://assets/v42/commons/cells/B_3F_0_-1.scn")
 var cell:=scene.instantiate();root.add_child(cell)
 var mechanism:=cell.find_child("Movement",true,false)
 if not mechanism:push_error("Clock train missing");quit(1);return
 mechanism.show_reading(720,0.0)
 var initial:Dictionary={}
 for m in mechanism.get_children():initial[m.name]=m.rotation.z
 mechanism.show_reading(720,.8)
 var spin:={}
 for m in mechanism.get_children():spin[m.name]=angle_difference(initial[m.name],m.rotation.z)
 var d:float=spin.gear_18
 var ratio13:float=spin.gear_13/d
 var ratio11:float=spin.gear_11/d
 mechanism.show_reading(720,8.)
 var stopped:float=mechanism.get_node("gear_18").rotation.z
 mechanism.show_reading(720,59.)
 var stopped_diff:=absf(angle_difference(stopped,mechanism.get_node("gear_18").rotation.z))
 mechanism.show_reading(752,30.)
 var hour_error:=absf(angle_difference(-TAU*(12.+32.5/60.)/12.,mechanism.get_node("Hour").rotation.z))
 var minute_error:=absf(angle_difference(-TAU*32.5/60.,mechanism.get_node("Minute").rotation.z))
 var ok:=absf(d)>.10 and absf(ratio13+18./13.)<.002 and absf(ratio11-18./11.)<.002 and stopped_diff<.0001 and hour_error+minute_error<.0001
 var results:={"pass":ok,"packed_scene":scene.resource_path,"gears_and_hands":mechanism.get_child_count(),"gear_13_to_18_rotation":ratio13,"gear_11_to_18_rotation":ratio11,"off_programme_drift_rad":stopped_diff,"minute_error":minute_error,"hour_error":hour_error}
 var out:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);out.store_string(JSON.stringify(results));out.close()
 print("COMMONS_ESCAPEMENT ",results)
 cell.free();quit(0 if ok else 1)
