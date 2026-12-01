extends RefCounted
## One complete left-to-left cycle, in unscaled model metres.
const CYCLE_METRES := 1.12
const STANCE := 0.58
static var libraries: Dictionary = {}

static func ankle(phase: float) -> Vector2:
 var half_plant := CYCLE_METRES * STANCE * .5
 if phase < STANCE:
  return Vector2(-half_plant + CYCLE_METRES * phase, 0.)
 var swing := (phase - STANCE) / (1. - STANCE)
 # Match ground speed at toe-off and heel-strike, including at the cycle seam.
 var travel := lerpf(half_plant, -half_plant, smoothstep(0., 1., swing))
 travel += CYCLE_METRES * (1. - STANCE) * swing * (1. - swing) * (1. - 2. * swing)
 return Vector2(travel, .084 * pow(sin(swing * PI), 1.6))

static func pivot_ankle(phase: float) -> Vector2:
 # Alternately pick up each shoe during a half-turn. Both are down at start and end.
 var lift := pow(sin(PI * clampf(phase * 2.,0.,1.)),2.)
 return Vector2(-.042 * lift,.060 * lift)

static func use_walk(player: AnimationPlayer, family: String) -> void:
 var original := player.get_animation_library("")
 # Each imported skeleton keeps its own track paths (even for identically named clips).
 var key := original.resource_path if not original.resource_path.is_empty() else str(original.get_instance_id())
 if not libraries.has(key):
  var library := original.duplicate(false) as AnimationLibrary
  library.remove_animation("Walk")
  library.add_animation("Walk", load("res://assets/v40/people/" + family + "-walk.res"))
  library.add_animation("Pivot", load("res://assets/v40/people/" + family + "-pivot.res"))
  libraries[key] = library
 player.remove_animation_library("")
 player.add_animation_library("", libraries[key])
