class_name DimensionState
extends RefCounted
## The player's dimension stack. Pure logic: time enters only through tick(delta), randomness only
## through the seeded `rng`. Events are raised on EventBus after each mutation completes.
##
## Terms: the "stack" is the ordered list of unlocked dimension ids, index 0 being the base plane.
## A "root" is a dimension id with variants stripped (see DimensionDef.root_id); locks, and the
## active lock a dimension was unlocked with, are keyed by root so they survive a variant switch.

const SERIALIZATION_VERSION := 1

var catalog: DimensionCatalog
var rules: DimensionRules
var progress: DimensionProgress = DimensionProgress.new()
var erosion: DimensionErosion
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var stack: Array[StringName] = [DimensionCatalog.BASE_ID]
var active_id: StringName = DimensionCatalog.BASE_ID
## root id -> id of the lock the dimension is currently running under.
var active_locks: Dictionary = {}
## Locks still obtainable (not active, not eliminated), in catalog order.
var lock_pool: Array[StringName] = []
var eliminated_locks: Array[StringName] = []
## Dimension ids given up by a variant switch. Their roots cannot be unlocked again.
var sacrificed: Array[StringName] = []
var elapsed: float = 0.0
var is_game_over: bool = false

var _seed: int


func _init(p_catalog: DimensionCatalog, p_rules: DimensionRules = null, p_seed: int = 1) -> void:
	catalog = p_catalog
	rules = p_rules if p_rules else DimensionRules.new()
	erosion = DimensionErosion.new(rules)
	_seed = p_seed
	rng.seed = p_seed
	lock_pool.assign(catalog.lock_order)


# --- queries -----------------------------------------------------------------------------

func is_unlocked(dimension_id: StringName) -> bool:
	return stack.has(dimension_id)


func active_index() -> int:
	return stack.find(active_id)


## Planes that can still be lost; the base plane is not one.
func lives() -> int:
	return stack.size() - 1


func total_complexity() -> int:
	var total := 0
	for dimension_id in stack:
		total += catalog.get_dimension(dimension_id).complexity_cost
	return total


func abilities() -> Array[StringName]:
	return _union_over_stack(&"ability_unlocks")


func mechanics() -> Array[StringName]:
	return _union_over_stack(&"mechanic_unlocks")


func erosion_of(dimension_id: StringName) -> float:
	return erosion.erosion_of(dimension_id)


## Dimensions whose erosion is at or above the warning threshold.
func at_risk() -> Array[StringName]:
	var result: Array[StringName] = []
	for dimension_id in stack:
		if dimension_id != DimensionCatalog.BASE_ID and erosion_of(dimension_id) >= rules.warning_threshold:
			result.append(dimension_id)
	return result


func active_lock_of(dimension_id: StringName) -> LockDef:
	var lock_id: StringName = active_locks.get(catalog.root_of(dimension_id), &"")
	return catalog.get_lock(lock_id)


## Content tier a dimension introduces: the complexity of the lock it is running under.
func content_tier(dimension_id: StringName) -> int:
	var lock := active_lock_of(dimension_id)
	return lock.complexity() if lock else 1


func locks_remaining_for(root_id: StringName) -> Array[LockDef]:
	var result: Array[LockDef] = []
	for lock_id in lock_pool:
		var lock := catalog.get_lock(lock_id)
		if lock.dimension_id == root_id:
			result.append(lock)
	return result


## Locked dimensions that no remaining lock can ever open.
func unreachable_dimensions() -> Array[StringName]:
	var result: Array[StringName] = []
	for dimension: DimensionDef in catalog.dimensions.values():
		var dimension_id := dimension.id
		if dimension.is_variant() or not _is_root_open(dimension_id):
			continue
		if locks_remaining_for(dimension_id).is_empty():
			result.append(dimension_id)
	return result


# --- progress and unlocking --------------------------------------------------------------

## Returns the unlocked dimension id, or &"" if the kill did not complete any lock.
func record_boss_kill(boss_id: StringName) -> StringName:
	if is_game_over:
		return &""
	progress.record_boss_kill(boss_id)
	return try_unlock()


func set_world_condition(condition_id: StringName, value: bool = true) -> StringName:
	if is_game_over:
		return &""
	progress.set_world_flag(condition_id, value)
	return try_unlock()


## Unlocks via the most complex satisfied lock (earliest in the pool on ties). A single kill can
## only satisfy several locks at once while no elimination has happened yet.
func try_unlock() -> StringName:
	if is_game_over:
		return &""
	var best: LockDef = null
	for lock_id in lock_pool:
		var lock := catalog.get_lock(lock_id)
		if not _is_root_open(lock.dimension_id) or not lock.is_satisfied(progress):
			continue
		if best == null or lock.complexity() > best.complexity():
			best = lock
	if best == null:
		return &""
	var dimension_id := best.dimension_id
	unlock_with_lock(best.id)
	return dimension_id


## Ignores the lock's condition; used by try_unlock and by debug tooling.
func unlock_with_lock(lock_id: StringName) -> bool:
	if is_game_over or not lock_pool.has(lock_id):
		return false
	var lock := catalog.get_lock(lock_id)
	var dimension_id := lock.dimension_id
	if not _is_root_open(dimension_id):
		return false

	var previous_id := active_id
	stack.append(dimension_id)
	active_locks[dimension_id] = lock_id
	lock_pool.erase(lock_id)
	var signature := lock.signature()
	var eliminated: Array[StringName] = []
	for other_id in lock_pool.duplicate():
		if catalog.get_lock(other_id).signature() == signature:
			lock_pool.erase(other_id)
			eliminated_locks.append(other_id)
			eliminated.append(other_id)
	progress.clear_boss_kills()
	active_id = dimension_id

	EventBus.emit(DimensionUnlocked.new(dimension_id, lock_id, signature, eliminated))
	EventBus.emit(DimensionSwitched.new(previous_id, dimension_id, DimensionSwitched.Reason.UNLOCK))
	return true


## Re-runs a dimension under another of its locks, changing its content tier. The old lock
## returns to the pool. Does not trigger elimination.
func cycle_lock(dimension_id: StringName, lock_id: StringName = &"") -> bool:
	var root := catalog.root_of(dimension_id)
	if is_game_over or not _is_root_in_stack(root):
		return false
	var candidates := _cycle_candidates(root)
	if candidates.is_empty():
		return false
	var chosen: StringName = &""
	if lock_id != &"":
		if not candidates.has(lock_id):
			return false
		chosen = lock_id
	else:
		chosen = _next_in_catalog_order(candidates, active_locks.get(root, &""))
	var previous_lock_id: StringName = active_locks.get(root, &"")
	active_locks[root] = chosen
	lock_pool.erase(chosen)
	if previous_lock_id != &"":
		_return_to_pool(previous_lock_id)
	return true


## Swaps the dimension in a stack slot for one of its variants. The original is sacrificed;
## the variant must cost the same so total complexity is unchanged.
func switch_variant(slot_dimension_id: StringName, variant_id: StringName) -> bool:
	var slot_index := stack.find(slot_dimension_id)
	if is_game_over or slot_index <= 0 or sacrificed.has(variant_id) or stack.has(variant_id):
		return false
	var variant := catalog.get_dimension(variant_id)
	var slot_dimension := catalog.get_dimension(slot_dimension_id)
	if variant == null or not variant.is_variant() or variant.root_id() != slot_dimension.root_id():
		return false
	if variant.complexity_cost != slot_dimension.complexity_cost:
		return false
	if variant.variant_requirement and not variant.variant_requirement.is_satisfied(progress):
		return false

	stack[slot_index] = variant_id
	sacrificed.append(slot_dimension_id)
	erosion.rename(slot_dimension_id, variant_id)
	if active_id == slot_dimension_id:
		active_id = variant_id
		EventBus.emit(DimensionSwitched.new(slot_dimension_id, variant_id, DimensionSwitched.Reason.VARIANT))
	return true


# --- navigation --------------------------------------------------------------------------

func switch_to(dimension_id: StringName, reason: DimensionSwitched.Reason = DimensionSwitched.Reason.PLAYER) -> bool:
	if is_game_over or dimension_id == active_id or not stack.has(dimension_id):
		return false
	var previous_id := active_id
	active_id = dimension_id
	EventBus.emit(DimensionSwitched.new(previous_id, dimension_id, reason))
	return true


## Moves along the stack without wrapping; false at either end.
func switch_relative(offset: int) -> bool:
	var target_index := active_index() + offset
	if target_index < 0 or target_index >= stack.size():
		return false
	return switch_to(stack[target_index])


func reset_to_base() -> bool:
	return switch_to(DimensionCatalog.BASE_ID, DimensionSwitched.Reason.RESET)


# --- loss and time -----------------------------------------------------------------------

## A death. Returns the dimension lost, or &"" when there was nothing to lose (game over).
func lose_plane() -> StringName:
	if is_game_over:
		return &""
	if lives() == 0:
		is_game_over = true
		EventBus.emit(DimensionRunEnded.new())
		return &""
	var lost_id := _choose_plane_to_lose()
	var switched_from := _remove_dimension(lost_id)
	EventBus.emit(DimensionLost.new(lost_id, DimensionLost.Reason.DEATH, lives()))
	if switched_from != &"":
		EventBus.emit(DimensionSwitched.new(switched_from, active_id, DimensionSwitched.Reason.LOSS))
	return lost_id


func tick(delta: float) -> void:
	if is_game_over or delta <= 0.0:
		return
	elapsed += delta
	var step := erosion.advance(delta, stack, active_index())
	var lost: Array[StringName] = step["lost"]
	for dimension_id in lost:
		_remove_dimension(dimension_id)
	for dimension_id: StringName in step["warnings"]:
		EventBus.emit(ErosionWarning.new(dimension_id, erosion_of(dimension_id)))
	for dimension_id in lost:
		EventBus.emit(DimensionLost.new(dimension_id, DimensionLost.Reason.EROSION, lives()))


# --- serialization -----------------------------------------------------------------------

## Plain data only (strings, numbers, arrays, dictionaries); 64-bit rng values are strings so
## a JSON round trip cannot lose precision.
func to_dict() -> Dictionary:
	var locks_data := {}
	for root: StringName in active_locks:
		locks_data[String(root)] = String(active_locks[root])
	return {
		"version": SERIALIZATION_VERSION,
		"stack": _names_to_strings(stack),
		"active": String(active_id),
		"active_locks": locks_data,
		"lock_pool": _names_to_strings(lock_pool),
		"eliminated_locks": _names_to_strings(eliminated_locks),
		"sacrificed": _names_to_strings(sacrificed),
		"progress": progress.to_dict(),
		"erosion": erosion.to_dict(),
		"elapsed": elapsed,
		"is_game_over": is_game_over,
		"rng_seed": str(_seed),
		"rng_state": str(rng.state),
	}


## Ids unknown to `p_catalog` are dropped. Returns null for an unsupported version.
static func from_dict(data: Dictionary, p_catalog: DimensionCatalog, p_rules: DimensionRules = null) -> DimensionState:
	if int(data.get("version", 0)) != SERIALIZATION_VERSION:
		return null
	var state := DimensionState.new(p_catalog, p_rules, int(data.get("rng_seed", "1")))
	state.rng.state = int(data.get("rng_state", str(state.rng.state)))
	state.stack = state._known_dimensions(data.get("stack", []))
	if state.stack.is_empty() or state.stack[0] != DimensionCatalog.BASE_ID:
		state.stack.push_front(DimensionCatalog.BASE_ID)
	var saved_active := StringName(data.get("active", String(DimensionCatalog.BASE_ID)))
	state.active_id = saved_active if state.stack.has(saved_active) else DimensionCatalog.BASE_ID
	state.lock_pool = state._known_locks(data.get("lock_pool", []))
	state.eliminated_locks = state._known_locks(data.get("eliminated_locks", []))
	state.sacrificed = state._known_dimensions(data.get("sacrificed", []))
	var locks_data: Dictionary = data.get("active_locks", {})
	for root_name: String in locks_data:
		var lock_id := StringName(locks_data[root_name])
		if p_catalog.get_lock(lock_id):
			state.active_locks[StringName(root_name)] = lock_id
	state.progress = DimensionProgress.from_dict(data.get("progress", {}))
	state.erosion.load_dict(data.get("erosion", {}))
	state.elapsed = float(data.get("elapsed", 0.0))
	state.is_game_over = bool(data.get("is_game_over", false))
	return state


# --- internals ---------------------------------------------------------------------------

func _is_root_in_stack(root_id: StringName) -> bool:
	for dimension_id in stack:
		if catalog.root_of(dimension_id) == root_id:
			return true
	return false


func _is_root_open(root_id: StringName) -> bool:
	return catalog.get_dimension(root_id) != null and root_id != DimensionCatalog.BASE_ID \
			and not _is_root_in_stack(root_id) and not sacrificed.has(root_id)


func _cycle_candidates(root_id: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	for lock_id in lock_pool:
		var lock := catalog.get_lock(lock_id)
		if lock.dimension_id != root_id:
			continue
		if rules.cycle_requires_condition and not lock.is_satisfied(progress):
			continue
		result.append(lock_id)
	return result


func _next_in_catalog_order(candidates: Array[StringName], current_id: StringName) -> StringName:
	var current_position := catalog.lock_order.find(current_id)
	for candidate in candidates:
		if catalog.lock_order.find(candidate) > current_position:
			return candidate
	return candidates[0]


func _return_to_pool(lock_id: StringName) -> void:
	lock_pool.append(lock_id)
	lock_pool.sort_custom(_compare_by_catalog_order)


func _compare_by_catalog_order(a: StringName, b: StringName) -> bool:
	return catalog.lock_order.find(a) < catalog.lock_order.find(b)


func _choose_plane_to_lose() -> StringName:
	if rules.loss_policy == DimensionRules.LossPolicy.RANDOM:
		return stack[rng.randi_range(1, stack.size() - 1)]
	return stack[stack.size() - 1]


## Removes a dimension and re-homes the active plane if needed. Returns the previously active
## id when the active dimension changed, otherwise &"". Raises no events.
func _remove_dimension(dimension_id: StringName) -> StringName:
	var index := stack.find(dimension_id)
	stack.remove_at(index)
	erosion.forget(dimension_id)
	var root := catalog.root_of(dimension_id)
	var lock_id: StringName = active_locks.get(root, &"")
	active_locks.erase(root)
	if lock_id != &"":
		_return_to_pool(lock_id)
	if active_id == dimension_id:
		active_id = stack[maxi(index - 1, 0)]
		return dimension_id
	return &""


func _union_over_stack(property_name: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	for dimension_id in stack:
		var values: Array[StringName] = catalog.get_dimension(dimension_id).get(property_name)
		for value in values:
			if not result.has(value):
				result.append(value)
	return result


func _known_dimensions(names: Array) -> Array[StringName]:
	var result: Array[StringName] = []
	for dimension_name: String in names:
		if catalog.get_dimension(StringName(dimension_name)):
			result.append(StringName(dimension_name))
	return result


func _known_locks(names: Array) -> Array[StringName]:
	var result: Array[StringName] = []
	for lock_name: String in names:
		if catalog.get_lock(StringName(lock_name)):
			result.append(StringName(lock_name))
	return result


static func _names_to_strings(names: Array[StringName]) -> Array:
	var result: Array = []
	for entry in names:
		result.append(String(entry))
	return result
