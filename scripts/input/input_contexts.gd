class_name InputContexts
extends RefCounted
## Registry of the game's GUIDE mapping contexts under stable string ids, so a saved rebind can
## name a context across runs (GUIDE keys its remapping config by Resource identity, which does
## not survive a restart).
##
## A scheme builds its context lazily and calls `register()` right before enabling it. A game
## lists its scheme setups with `add_builder()` so `ensure_all()` can build every context before
## a stored document is validated or applied.

static var _by_id: Dictionary = {}
static var _builders: Array[Callable] = []


## Idempotent per id. Raises `InputContextRegistered` the first time so saved rebinds are
## applied before the caller enables the context.
static func register(id: StringName, context: GUIDEMappingContext) -> void:
	if _by_id.get(id) == context:
		return
	_by_id[id] = context
	EventBus.emit(InputContextRegistered.new(id))


## A callable that builds (and so registers) one or more contexts. Idempotent per callable.
static func add_builder(builder: Callable) -> void:
	if not _builders.has(builder):
		_builders.append(builder)


static func ensure_all() -> void:
	for builder in _builders:
		builder.call()


static func context_for(id: StringName) -> GUIDEMappingContext:
	return _by_id.get(id)


static func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(_by_id.keys())
	return out


## Tests only.
static func reset() -> void:
	_by_id.clear()
	_builders.clear()


## The mapping for `action_name` in a registered context; null if none.
static func mapping_for(id: StringName, action_name: StringName) -> GUIDEActionMapping:
	var context := context_for(id)
	if context == null:
		return null
	for mapping: GUIDEActionMapping in context.mappings:
		if mapping.action.name == action_name:
			return mapping
	return null


## Whether the PLAYER may rebind slot `slot` of the action: the action opted in
## (`GUIDEAction.is_remappable`, set by `InputActionFactory` for every non-dev action) and the
## slot exists.
static func is_slot_remappable(id: StringName, action_name: StringName, slot: int) -> bool:
	var mapping := mapping_for(id, action_name)
	return mapping != null and mapping.action.is_remappable \
			and slot >= 0 and slot < mapping.input_mappings.size()


## The input a slot has with no rebind; null when the slot does not exist.
static func default_input(id: StringName, action_name: StringName, slot: int) -> GUIDEInput:
	var mapping := mapping_for(id, action_name)
	if mapping == null or slot < 0 or slot >= mapping.input_mappings.size():
		return null
	return mapping.input_mappings[slot].input
