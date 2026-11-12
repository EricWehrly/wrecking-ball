class_name HeroWoundsChanged
extends RefCounted
## EventBus: The hero's wound load per zone (index = `Wounds.Zone`, 0 to 1) changed; `lasting` is the part that stays until healed.

var loads: PackedFloat32Array
var lasting: PackedFloat32Array


func _init(p_loads: PackedFloat32Array, p_lasting: PackedFloat32Array) -> void:
	loads = p_loads
	lasting = p_lasting
