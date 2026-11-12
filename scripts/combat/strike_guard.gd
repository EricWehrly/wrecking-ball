class_name StrikeGuard
extends RefCounted
## How a fighter answers a strike about to land. The base guard never defends; `HeroGuard` does
## (the whirl and the parry).

enum Defence { NONE, WHIRL, PARRY }


func defend(_attacker: RaftWalker) -> Defence:
	return Defence.NONE


func tick(_delta: float) -> void:
	pass
