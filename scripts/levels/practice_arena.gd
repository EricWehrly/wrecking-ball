class_name PracticeArena
extends RaftSandbox
## Practice: the sandbox with nobody in it until you call them. 1-5 spawn a set of fighters round
## your ball, replacing whoever is there; hold Alt for larger ones (`EnemyArchetype.enlarged`;
## Shift is the dodge and Ctrl the footwork toggle, so neither can be the modifier).
## A bout that ends doesn't restart the scene (the water throws you back as usual): call the next
## set. Everything else (walking, footwork, the swing, `--armed-balls`) is the sandbox's.
##
## `etk godot --path . res://scenes/levels/practice.tscn`; `-- --practice-set=3` (or `=3L` for the
## larger ones) starts with a set already in, for review clips.

const SETS: Array[Array] = [
	[&"thug"],
	[&"shieldman"],
	[&"spearman", &"brute"],
	[&"netter", &"veles", &"laquearius"],
	[&"thug", &"shieldman", &"scissor", &"basher"],
]
const SET_KEYS: Array[StringName] = [&"practice_1", &"practice_2", &"practice_3", &"practice_4", &"practice_5"]

const SET_ARG := "--practice-set="

var _squad: Node3D


func _ready() -> void:
	super()
	for arg in user_args():
		if arg.begins_with(SET_ARG):
			var choice := arg.trim_prefix(SET_ARG)
			spawn_set(clampi(choice.to_int() - 1, 0, SETS.size() - 1), choice.ends_with("L"))


func _enemy_ids() -> Array[StringName]:
	return []


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	for index in SET_KEYS.size():
		if DebugKeys.matches(event, DebugKeys.key_for(SET_KEYS[index])):
			spawn_set(index, (event as InputEventKey).alt_pressed)
			get_viewport().set_input_as_handled()
			return


## Replaces whoever is fighting with set `index` (0-based), larger when `large`.
func spawn_set(index: int, large: bool) -> Array[RaftEnemy]:
	clear_squad()
	_squad = Node3D.new()
	_squad.name = "Squad"
	add_child(_squad)
	var archetypes: Array[EnemyArchetype] = []
	for id: StringName in SETS[index]:
		var archetype := EnemyArchetypes.by_id(id)
		archetypes.append(archetype.enlarged() if large else archetype)
	enemies = EnemyRafts.spawn_ring_of(_squad, raft, walker, rig, archetypes, user_args().has(ARMED_ARG))
	bout.start(walker, enemies)
	print("Practice: %s" % ", ".join(archetypes.map(_archetype_name)))
	return enemies


func _archetype_name(archetype: EnemyArchetype) -> String:
	return archetype.display_name


func clear_squad() -> void:
	enemies = []
	if _squad == null:
		return
	remove_child(_squad)
	_squad.queue_free()
	_squad = null


func _on_bout_ended(event: BoutEnded) -> void:
	print("Practice bout %s: press 1-5 for the next set" % ("won" if event.won else "lost"))
