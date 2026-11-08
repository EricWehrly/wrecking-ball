class_name DropRule
extends Resource
## What an enemy leaves behind: a chance of one gun, picked by weight. Pure data plus one draw from the caller's rng.

@export_range(0.0, 1.0) var chance: float = 0.5
@export var guns: Array[CombatGunSpec] = []
## Parallel to `guns`; a missing entry counts as 1.
@export var weights: PackedFloat32Array = PackedFloat32Array()
## The dropped gun slides toward the ball at this speed (m/s) so a kill a few metres away is still collectable.
@export var toss_speed: float = 3.0
@export var drop_height: float = 0.15


## Two draws, always in the same order: whether anything drops, then which gun.
func pick(rng: RandomNumberGenerator) -> CombatGunSpec:
	if guns.is_empty() or rng.randf() >= chance:
		return null
	var total := 0.0
	for index in guns.size():
		total += weight_at(index)
	var roll := rng.randf() * total
	for index in guns.size():
		roll -= weight_at(index)
		if roll < 0.0:
			return guns[index]
	return guns.back()


func weight_at(index: int) -> float:
	return weights[index] if index < weights.size() else 1.0
