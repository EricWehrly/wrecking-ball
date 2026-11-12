class_name WoundTaken
extends RefCounted
## EventBus: `walker` took a hit at `point` on `zone` (`Wounds.Zone`) at `tier` (`Wounds.Tier`); `is_hero` when it was the hero (the HUD reports those).

var walker: RaftWalker
var zone: int
var tier: int
var point: Vector3
var is_hero: bool


func _init(p_walker: RaftWalker, p_zone: int, p_tier: int, p_point: Vector3, p_is_hero: bool) -> void:
	walker = p_walker
	zone = p_zone
	tier = p_tier
	point = p_point
	is_hero = p_is_hero
