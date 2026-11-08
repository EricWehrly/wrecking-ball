class_name DimensionProgress
extends RefCounted
## What the player has done toward the *current* unlock attempt: boss kills (reset when a
## dimension unlocks) and world-condition flags (persist across attempts).

var boss_kills: Dictionary = {}
var world_flags: Dictionary = {}


func record_boss_kill(boss_id: StringName) -> void:
	boss_kills[boss_id] = int(boss_kills.get(boss_id, 0)) + 1


func set_world_flag(flag_id: StringName, value: bool = true) -> void:
	if value:
		world_flags[flag_id] = true
	else:
		world_flags.erase(flag_id)


func has_world_flag(flag_id: StringName) -> bool:
	return world_flags.has(flag_id)


func has_killed(boss_id: StringName) -> bool:
	return int(boss_kills.get(boss_id, 0)) > 0


func total_boss_kills() -> int:
	var total := 0
	for count: int in boss_kills.values():
		total += count
	return total


func clear_boss_kills() -> void:
	boss_kills.clear()


func to_dict() -> Dictionary:
	var kills := {}
	for boss_id: StringName in boss_kills:
		kills[String(boss_id)] = boss_kills[boss_id]
	var flags: Array = []
	for flag_id: StringName in world_flags:
		flags.append(String(flag_id))
	flags.sort()
	return {"boss_kills": kills, "world_flags": flags}


static func from_dict(data: Dictionary) -> DimensionProgress:
	var progress := DimensionProgress.new()
	var kills: Dictionary = data.get("boss_kills", {})
	for boss_name: String in kills:
		progress.boss_kills[StringName(boss_name)] = int(kills[boss_name])
	for flag_name: String in data.get("world_flags", []):
		progress.world_flags[StringName(flag_name)] = true
	return progress
