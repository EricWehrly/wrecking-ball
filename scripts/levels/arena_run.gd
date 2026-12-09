class_name ArenaRun
extends RaftSandbox
## The game: a run through the colosseum's rooms (`RoomDirector`, `RoomSequence`). It opens on the
## hero, her ball and the water and nothing else; the colosseum builds in behind the camera as it
## tilts up. The mace comes with the first gateway. `-- --room=<n>` starts at room n with the mace
## in hand, `-- --intro-seconds=<s>` sets the opening tilt (0 skips it).

const ROOM_ARG := "--room="
const INTRO_ARG := "--intro-seconds="
const DEFAULT_INTRO_SECONDS := 7.0

var director: RoomDirector

var _intro_seconds := DEFAULT_INTRO_SECONDS
var _resting_pitch := 0.0


func _after_ready() -> void:
	walker.jog_mode = true
	rig.set_equipped(false)
	hud.show_wounds(_int_arg(ROOM_ARG, 0) > 0)
	director = RoomDirector.new()
	director.name = "RoomDirector"
	director.resting_pitch = _resting_pitch
	add_child(director)
	director.start(self, _intro_seconds, _int_arg(ROOM_ARG, 0))


func _configure_camera() -> void:
	super()
	_intro_seconds = _arg_float(INTRO_ARG, DEFAULT_INTRO_SECONDS)
	_resting_pitch = camera_rig.orbit.pitch
	if _intro_seconds > 0.0 and _int_arg(ROOM_ARG, 0) == 0:
		camera_rig.orbit.pitch = RoomDirector.INTRO_PITCH


func _staged_arena() -> bool:
	return true


func _enemy_ids() -> Array[StringName]:
	return []


## A won bout opens the gate and a lost one is retried: the director's business, not a restart.
func _on_bout_ended(_event: BoutEnded) -> void:
	pass


func _int_arg(prefix: String, fallback: int) -> int:
	return int(_arg_float(prefix, float(fallback)))
