class_name LockDef
extends Resource
## One way to unlock a dimension. Locks are design information: the player never sees these.
##
## `signature()` is the lock-elimination key. Two locks with the same signature carry the
## exact same condition, regardless of which dimension they belong to.

enum ConditionType {
	KILL_BOSSES,
	BOSS_COMBINATION,
	WORLD_CONDITION,
	COMPOSITE,
}

@export var id: StringName
@export var dimension_id: StringName
@export var condition_type: ConditionType = ConditionType.KILL_BOSSES
@export var boss_count: int = 1
@export var boss_ids: Array[StringName] = []
@export var world_condition_ids: Array[StringName] = []
@export var parts: Array[LockDef] = []


static func kill_bosses(p_id: StringName, p_dimension_id: StringName, count: int) -> LockDef:
	var lock := LockDef.new()
	lock.id = p_id
	lock.dimension_id = p_dimension_id
	lock.condition_type = ConditionType.KILL_BOSSES
	lock.boss_count = count
	return lock


static func boss_combination(p_id: StringName, p_dimension_id: StringName, bosses: Array[StringName]) -> LockDef:
	var lock := LockDef.new()
	lock.id = p_id
	lock.dimension_id = p_dimension_id
	lock.condition_type = ConditionType.BOSS_COMBINATION
	lock.boss_ids = bosses
	return lock


static func world_condition(p_id: StringName, p_dimension_id: StringName, conditions: Array[StringName]) -> LockDef:
	var lock := LockDef.new()
	lock.id = p_id
	lock.dimension_id = p_dimension_id
	lock.condition_type = ConditionType.WORLD_CONDITION
	lock.world_condition_ids = conditions
	return lock


static func composite(p_id: StringName, p_dimension_id: StringName, p_parts: Array[LockDef]) -> LockDef:
	var lock := LockDef.new()
	lock.id = p_id
	lock.dimension_id = p_dimension_id
	lock.condition_type = ConditionType.COMPOSITE
	lock.parts = p_parts
	return lock


## Canonical text of the condition only (not id or dimension), with order-insensitive parts sorted.
func signature() -> String:
	match condition_type:
		ConditionType.KILL_BOSSES:
			return "kill:%d" % boss_count
		ConditionType.BOSS_COMBINATION:
			return "combo:" + "+".join(_sorted_names(boss_ids))
		ConditionType.WORLD_CONDITION:
			return "world:" + "+".join(_sorted_names(world_condition_ids))
		ConditionType.COMPOSITE:
			var part_signatures: Array[String] = []
			for part: LockDef in parts:
				part_signatures.append(part.signature())
			part_signatures.sort()
			return "all(" + ",".join(part_signatures) + ")"
	return ""


## Rough size of the condition; also the content tier a dimension introduces when this lock is active.
func complexity() -> int:
	match condition_type:
		ConditionType.KILL_BOSSES:
			return maxi(boss_count, 1)
		ConditionType.BOSS_COMBINATION:
			return maxi(boss_ids.size(), 1)
		ConditionType.WORLD_CONDITION:
			return maxi(world_condition_ids.size(), 1)
		ConditionType.COMPOSITE:
			var total := 0
			for part: LockDef in parts:
				total += part.complexity()
			return maxi(total, 1)
	return 1


func is_satisfied(progress: DimensionProgress) -> bool:
	match condition_type:
		ConditionType.KILL_BOSSES:
			return progress.total_boss_kills() >= boss_count
		ConditionType.BOSS_COMBINATION:
			for boss_id: StringName in boss_ids:
				if not progress.has_killed(boss_id):
					return false
			return not boss_ids.is_empty()
		ConditionType.WORLD_CONDITION:
			for flag_id: StringName in world_condition_ids:
				if not progress.has_world_flag(flag_id):
					return false
			return not world_condition_ids.is_empty()
		ConditionType.COMPOSITE:
			for part: LockDef in parts:
				if not part.is_satisfied(progress):
					return false
			return not parts.is_empty()
	return false


static func _sorted_names(names: Array[StringName]) -> Array[String]:
	var sorted_names: Array[String] = []
	for entry: StringName in names:
		sorted_names.append(String(entry))
	sorted_names.sort()
	return sorted_names
