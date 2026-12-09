class_name ArenaBounds
extends Node
## Keeps every raft inside the colosseum. The wall is an ellipse; the gate's facade is a flat wall
## across the -Z end that only the open curtains break, into a passage the raft rides down. The
## arena has no collision of its own, so this nudges each raft (and whoever is standing on it) back.

const WALL_MARGIN := 1.0
const FACADE_STANDOFF := 0.3
## The curtains count as open past this much of their travel.
const OPEN_ENOUGH := 0.85
## Priority after every raft has moved its tick.
const PHYSICS_PRIORITY := 100

var gate: CurtainGate


func _init() -> void:
	process_physics_priority = PHYSICS_PRIORITY


func gate_is_open() -> bool:
	return gate != null and gate.open_amount >= OPEN_ENOUGH


func _physics_process(_delta: float) -> void:
	var open := gate_is_open()
	for node in get_tree().get_nodes_in_group(RaftFrame.GROUP):
		var raft := node as RaftFrame
		if raft != null:
			hold_in(raft, open)


## Pushes `raft` back inside (public so tests can step it).
func hold_in(raft: RaftFrame, gate_open: bool) -> void:
	var from := raft.center()
	var to := contained(from, raft.radius, gate_open)
	var push := to - from
	if push.length_squared() < 1e-10:
		return
	raft.global_position = to
	var into_wall := raft.velocity.dot(push.normalized())
	if into_wall < 0.0:
		raft.velocity -= push.normalized() * into_wall
	for rider in raft.riders():
		rider.global_position += push


## Where a raft centred at `center` with `radius` ends up: the same place when it is inside, else
## the nearest allowed one. `gate_open`: the curtains are back and the passage is a way through.
static func contained(center: Vector3, radius: float, gate_open: bool) -> Vector3:
	var x := center.x
	var z := center.z
	var facade_z := ColosseumLayout.gate_front_z()
	var door_half := CurtainGate.CLEAR_HALF_WIDTH_OPEN - radius
	var wall_z := facade_z + radius + FACADE_STANDOFF
	var back_z := facade_z - CurtainGate.PASSAGE_DEPTH + radius + FACADE_STANDOFF
	var in_facade_span := absf(x) <= CurtainGate.FACADE_HALF_WIDTH
	if gate_open and in_facade_span and z < facade_z - radius * 0.5:
		return Vector3(clampf(x, -door_half, door_half), center.y, maxf(z, back_z))
	if gate_open and absf(x) <= door_half and z < wall_z:
		return Vector3(x, center.y, maxf(z, back_z))
	var margin := radius + WALL_MARGIN
	var ellipse := Vector2(x / (ColosseumLayout.ARENA_A - margin), z / (ColosseumLayout.ARENA_B - margin)).length()
	if ellipse > 1.0:
		x /= ellipse
		z /= ellipse
	if absf(x) <= CurtainGate.FACADE_HALF_WIDTH and z < wall_z:
		z = wall_z
	return Vector3(x, center.y, z)
