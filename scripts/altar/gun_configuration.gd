class_name GunConfiguration
extends RefCounted
## The result of resolving preferences against available stock.

var body_id: StringName
## slot key -> component id; `&""` for an empty slot.
var picks: Dictionary = {}
var resolutions: Array[SlotResolution] = []
var stats: Dictionary = {}
## False when conditional rules kept flipping the outcome; `picks` is then the last iteration.
var converged: bool = true
var notes: PackedStringArray = PackedStringArray()


func pick(slot_key: StringName) -> StringName:
	return picks.get(slot_key, &"")


func picks_equal(other: GunConfiguration) -> bool:
	return body_id == other.body_id and picks == other.picks


func explain() -> String:
	var lines := PackedStringArray()
	lines.append(String(body_id))
	for resolution in resolutions:
		lines.append(resolution.text())
	for note in notes:
		lines.append("note: %s" % note)
	return "\n".join(lines)
