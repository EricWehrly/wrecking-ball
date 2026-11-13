class_name ShieldGuard
extends StrikeGuard
## A shield held forward: blocks any strike from an attacker inside `arc_degrees` of where its
## holder faces. Coming round the side (or over the top, with the wrecking ball) gets past it.

var holder: RaftWalker
var arc_degrees := 110.0


func _init(p_holder: RaftWalker, p_arc_degrees: float) -> void:
	holder = p_holder
	arc_degrees = p_arc_degrees


func defend(attacker: RaftWalker) -> Defence:
	return Defence.BLOCK if covers(attacker.global_position) else Defence.NONE


func covers(point: Vector3) -> bool:
	var toward := RaftFrame.tangent(point - holder.global_position, holder.up())
	if toward == Vector3.ZERO:
		return false
	return holder.facing().angle_to(toward) <= deg_to_rad(arc_degrees * 0.5)
