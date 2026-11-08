class_name DimensionDef
extends Resource
## Static description of one dimension. Enemy/terrain set ids are data only; nothing here
## spawns anything.

const ABILITY_DASH := &"dash"
const ABILITY_JUMP := &"jump"
const ABILITY_SLAM := &"slam"

@export var id: StringName
@export var display_name: String
@export var complexity_cost: int = 1
## Root dimension this one is a variant of; empty for a root dimension.
@export var variant_of: StringName
@export var ability_unlocks: Array[StringName] = []
@export var mechanic_unlocks: Array[StringName] = []
## Ordered by content tier: a higher-complexity active lock introduces more of the list.
@export var enemy_set_ids: Array[StringName] = []
@export var terrain_set_ids: Array[StringName] = []
## World conditions that must hold to switch a slot to this variant.
@export var variant_requirement: LockDef


func root_id() -> StringName:
	return variant_of if variant_of != &"" else id


func is_variant() -> bool:
	return variant_of != &""


func enemy_sets_for_tier(tier: int) -> Array[StringName]:
	var count := clampi(tier, 0, enemy_set_ids.size())
	var result: Array[StringName] = []
	result.assign(enemy_set_ids.slice(0, count))
	return result
