class_name RoomSpec
extends RefCounted
## One room of the run: who is on the water, how they are laid out, and what the screen says.

var enemy_ids: Array[StringName] = []
var hint := ""
## Their balls carry a spiked section.
var armed := false
## Metres of open water between the hero's ball and each enemy's, at the start.
var gap := EnemyRafts.GAP
## The arc the enemies stand in, centred straight ahead; 360 spaces them evenly all the way round.
var spread_degrees := 360.0


static func make(ids: Array[StringName], p_hint: String = "", p_gap: float = EnemyRafts.GAP, p_spread_degrees: float = 360.0) -> RoomSpec:
	var spec := RoomSpec.new()
	spec.enemy_ids = ids
	spec.hint = p_hint
	spec.gap = p_gap
	spec.spread_degrees = p_spread_degrees
	return spec


func is_empty() -> bool:
	return enemy_ids.is_empty()
