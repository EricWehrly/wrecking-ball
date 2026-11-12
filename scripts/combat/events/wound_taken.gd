class_name WoundTaken
extends RefCounted
## EventBus: `walker` took a hit on `zone` (`Wounds.Zone`) at `tier` (`Wounds.Tier`).

var walker: RaftWalker
var zone: int
var tier: int


func _init(p_walker: RaftWalker, p_zone: int, p_tier: int) -> void:
	walker = p_walker
	zone = p_zone
	tier = p_tier
