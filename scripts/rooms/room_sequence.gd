class_name RoomSequence
extends RefCounted
## The order of rooms in a run. The first few teach: an empty arrival, then one enemy at a time,
## each a different kind, then pairs, then the trio. After that rooms are generated: every other
## one introduces a kind not yet met, on its own; the rest mix the kinds met so far, a few more each
## time. Deterministic per index, so a room is the same on a retry.

const GENTLE_GAP := 7.0
const PAIR_SPREAD_DEGREES := 70.0
const TRIO_SPREAD_DEGREES := 130.0
## Kinds met in the generated rooms, in the order they are introduced.
const INTRODUCTIONS: Array[StringName] = [&"brute", &"boxer", &"laquearius", &"scissor", &"poleman", &"veles", &"basher"]
const MIX_FROM_COUNT := 3
const MAX_ENEMIES := 6
const ARMED_FROM_GENERATED := 6


static func authored() -> Array[RoomSpec]:
	return [
		RoomSpec.make([], "Roll your ball through the gateway: WASD or left stick. Q and E turn the camera."),
		RoomSpec.make([&"thug"], "Mouse moves your hand. Left click spins the ball; click again to launch it. Knock him into the water.", GENTLE_GAP),
		RoomSpec.make([&"shieldman"], "His shield turns the ball aside. Swing around it.", GENTLE_GAP),
		RoomSpec.make([&"spearman"], "A spear out-reaches you. Dodge with Shift, parry with right click.", GENTLE_GAP),
		RoomSpec.make([&"netter"], "Nets tangle the chain. Keep moving.", GENTLE_GAP),
		RoomSpec.make([&"thug", &"spearman"], "", GENTLE_GAP, PAIR_SPREAD_DEGREES),
		RoomSpec.make([&"shieldman", &"netter"], "", GENTLE_GAP, PAIR_SPREAD_DEGREES),
		RoomSpec.make([&"thug", &"shieldman", &"netter"], "", GENTLE_GAP, TRIO_SPREAD_DEGREES),
	]


static func authored_count() -> int:
	return authored().size()


static func room(index: int) -> RoomSpec:
	var fixed := authored()
	if index < fixed.size():
		return fixed[maxi(index, 0)]
	return generated(index - fixed.size())


## Room `step` after the authored ones. Even steps introduce the next kind not yet met (until
## they run out); the others mix everything met so far.
static func generated(step: int) -> RoomSpec:
	var introduced := mini(ceili(float(step) * 0.5), INTRODUCTIONS.size())
	if step % 2 == 0 and introduced < INTRODUCTIONS.size():
		return RoomSpec.make([INTRODUCTIONS[introduced]], "", GENTLE_GAP)
	var met := met_kinds(introduced)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 + step
	var count := mini(MIX_FROM_COUNT + floori(float(step) / 3.0), MAX_ENEMIES)
	var ids: Array[StringName] = []
	for _slot in count:
		ids.append(met[rng.randi_range(0, met.size() - 1)])
	var spec := RoomSpec.make(ids, "", EnemyRafts.GAP, minf(TRIO_SPREAD_DEGREES + 40.0 * float(count - MIX_FROM_COUNT), 360.0))
	spec.armed = step >= ARMED_FROM_GENERATED
	return spec


## The kinds the hero has met once `introduced` of the generated introductions are done.
static func met_kinds(introduced: int) -> Array[StringName]:
	var met: Array[StringName] = []
	for fixed in authored():
		for id in fixed.enemy_ids:
			if not met.has(id):
				met.append(id)
	for index in mini(introduced, INTRODUCTIONS.size()):
		met.append(INTRODUCTIONS[index])
	return met
