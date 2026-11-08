class_name InputBindings
extends RefCounted
## The player's rebinds, overrides only: loads the `input_bindings` document, applies it to GUIDE
## (`GUIDERemapper` builds a `GUIDERemappingConfig`, `GuideInternals.apply_remapping_config`
## installs it) and saves it on every change. Nothing calls this directly: a rebinding UI raises
## `InputRebindRequested` / `InputRebindRestoreRequested` / `InputRebindResetAllRequested`; a
## finished import of the document and a newly registered context (`InputContexts`) also re-apply
## it. `mount()` keeps one for the app's life (a bus subscription does not keep a RefCounted
## alive, hence the static).
##
## Document (schema 1), by NAME so it survives restarts and builds:
##   {"bindings": {"gameplay": {"jump": {"0": {"type": "key", "key": 69}, "1": null}}}}
## context id -> action name -> slot index (string: JSON object keys) -> an input
## (`InputBindingCodec`) or null (deliberately unbound). A slot with no entry has its default.
##
## Loading keeps entries for actions this build does not know (another build wrote them) and skips
## them when applying, so a round trip loses nothing. An import is held to the stricter
## `validate()`: unknown contexts, actions or slots refuse the document.
##
## Collisions: giving a slot an input another slot in the same context holds swaps them.
## Contexts do not conflict with each other.

const DOC_TYPE := &"input_bindings"
const SCHEMA_VERSION := 1

static var _instance: InputBindings

## context id -> action name -> slot string -> encoded input or null.
var _overrides: Dictionary = {}


## The process-wide service with the bindings document registered (per service instance, so a
## test that installs its own service gets the type too).
static func service() -> PersistenceService:
	var svc := PersistenceService.default_service()
	if not svc.has_type(DOC_TYPE):
		var type := DocumentType.make(DOC_TYPE, SCHEMA_VERSION, PersistRef.Owner.PROFILE, DocumentType.Sync.ELIGIBLE)
		type.validator = InputBindings.validate
		svc.register_type(type)
	return svc


static func document_ref() -> PersistRef:
	return service().profiles.ref(0, DOC_TYPE)


## Builds the app-wide instance and starts loading the stored document.
static func mount() -> InputBindings:
	if _instance == null:
		_instance = InputBindings.new()
		_instance.load_persisted()
	return _instance


## Tests only: drops the app-wide instance and its subscriptions.
static func unmount() -> void:
	if _instance != null:
		_instance.shutdown()
		_instance = null


## The input a slot has right now, rebinds included; null if unbound or the slot does not exist.
## Reads the default when nothing is mounted.
static func bound_input(context_id: StringName, action_name: StringName, slot: int) -> GUIDEInput:
	if _instance == null:
		return InputContexts.default_input(context_id, action_name, slot)
	return _instance.effective_input(context_id, action_name, slot)


static func is_rebound(context_id: StringName, action_name: StringName, slot: int) -> bool:
	return _instance != null and _instance.has_override(context_id, action_name, slot)


## '' if `payload` is a document this build can apply, else why not.
static func validate(payload: Variant) -> String:
	if not payload is Dictionary or not (payload as Dictionary).get("bindings") is Dictionary:
		return "not an input bindings document"
	InputContexts.ensure_all()
	var bindings: Dictionary = (payload as Dictionary)["bindings"]
	for context_key in bindings:
		var context_id := StringName(str(context_key))
		if InputContexts.context_for(context_id) == null:
			return "unknown input group %s" % context_id
		if not bindings[context_key] is Dictionary:
			return "%s is not an object" % context_id
		var actions: Dictionary = bindings[context_key]
		for action_key in actions:
			var action_name := StringName(str(action_key))
			if not actions[action_key] is Dictionary:
				return "%s is not an object" % action_name
			var slots: Dictionary = actions[action_key]
			for slot_key in slots:
				if not str(slot_key).is_valid_int():
					return "%s has a bad slot %s" % [action_name, slot_key]
				if not InputContexts.is_slot_remappable(context_id, action_name, int(str(slot_key))):
					return "%s slot %s can't be rebound" % [action_name, slot_key]
				var raw: Variant = slots[slot_key]
				if raw != null:
					var problem := InputBindingCodec.validate(raw)
					if not problem.is_empty():
						return "%s slot %s: %s" % [action_name, slot_key, problem]
	return ""


func _init() -> void:
	InputBindingsWatcher.install()
	EventBus.subscribe(InputRebindRequested, _on_rebind)
	EventBus.subscribe(InputRebindRestoreRequested, _on_restore)
	EventBus.subscribe(InputRebindResetAllRequested, _on_reset_all)
	EventBus.subscribe(InputContextRegistered, _on_context_registered)
	EventBus.subscribe(PersistenceTransferFinished, _on_transfer_finished)


func shutdown() -> void:
	EventBus.unsubscribe(InputRebindRequested, _on_rebind)
	EventBus.unsubscribe(InputRebindRestoreRequested, _on_restore)
	EventBus.unsubscribe(InputRebindResetAllRequested, _on_reset_all)
	EventBus.unsubscribe(InputContextRegistered, _on_context_registered)
	EventBus.unsubscribe(PersistenceTransferFinished, _on_transfer_finished)


## Replaces the live rebinds with the stored document (boot, or after an import).
func load_persisted() -> void:
	var result: PersistResult = await service().load_document(document_ref())
	var payload: Dictionary = result.payload if result.is_ok() and result.payload is Dictionary else {}
	_overrides = _sanitize(payload.get("bindings"))
	_apply()


func effective_input(context_id: StringName, action_name: StringName, slot: int) -> GUIDEInput:
	var slots := _slots(context_id, action_name)
	if slots.has(str(slot)):
		return InputBindingCodec.decode(slots[str(slot)])
	return InputContexts.default_input(context_id, action_name, slot)


func has_override(context_id: StringName, action_name: StringName, slot: int) -> bool:
	return _slots(context_id, action_name).has(str(slot))


func overrides_snapshot() -> Dictionary:
	return _overrides.duplicate(true)


func _on_rebind(ev: InputRebindRequested) -> void:
	if _assign(ev.context_id, ev.action_name, ev.slot, ev.input):
		await _changed()


func _on_restore(ev: InputRebindRestoreRequested) -> void:
	var default := InputContexts.default_input(ev.context_id, ev.action_name, ev.slot)
	if _assign(ev.context_id, ev.action_name, ev.slot, default):
		await _changed()


func _on_reset_all(_ev: InputRebindResetAllRequested) -> void:
	if _overrides.is_empty():
		return
	_overrides.clear()
	await _changed()


func _on_context_registered(_ev: InputContextRegistered) -> void:
	_apply()


func _on_transfer_finished(ev: PersistenceTransferFinished) -> void:
	if ev.direction == PersistenceTransferRequested.Direction.IMPORT and ev.replaced(document_ref().key()):
		await load_persisted()


func _changed() -> void:
	_apply()
	await service().save_document(document_ref(), {"bindings": _overrides.duplicate(true)})


## True if anything changed.
func _assign(context_id: StringName, action_name: StringName, slot: int, input: GUIDEInput) -> bool:
	if not InputContexts.is_slot_remappable(context_id, action_name, slot):
		return false
	var previous := effective_input(context_id, action_name, slot)
	if previous != null and input != null and previous.is_same_as(input):
		return false
	if previous == null and input == null:
		return false
	if input != null:
		var holder := _other_slot_holding(context_id, action_name, slot, input)
		if not holder.is_empty():
			_store(context_id, holder.action, holder.slot, previous)
	_store(context_id, action_name, slot, input)
	return true


## {action, slot} of another player-rebindable slot of the context that holds `input`, or {}.
func _other_slot_holding(context_id: StringName, action_name: StringName, slot: int, input: GUIDEInput) -> Dictionary:
	for mapping: GUIDEActionMapping in InputContexts.context_for(context_id).mappings:
		for index in mapping.input_mappings.size():
			if mapping.action.name == action_name and index == slot:
				continue
			if not InputContexts.is_slot_remappable(context_id, mapping.action.name, index):
				continue
			var held := effective_input(context_id, mapping.action.name, index)
			if held != null and held.is_same_as(input):
				return {"action": mapping.action.name, "slot": index}
	return {}


## Records `input` for a slot, dropping the entry when it equals the default.
func _store(context_id: StringName, action_name: StringName, slot: int, input: GUIDEInput) -> void:
	var default := InputContexts.default_input(context_id, action_name, slot)
	var context_key := String(context_id)
	var action_key := String(action_name)
	var slot_key := str(slot)
	var matches_default := (input == null and default == null) or (input != null and default != null and default.is_same_as(input))
	if matches_default:
		_erase(context_key, action_key, slot_key)
		return
	if not _overrides.has(context_key):
		_overrides[context_key] = {}
	if not _overrides[context_key].has(action_key):
		_overrides[context_key][action_key] = {}
	_overrides[context_key][action_key][slot_key] = InputBindingCodec.encode(input) if input != null else null


func _erase(context_key: String, action_key: String, slot_key: String) -> void:
	if not _overrides.has(context_key) or not _overrides[context_key].has(action_key):
		return
	_overrides[context_key][action_key].erase(slot_key)
	if _overrides[context_key][action_key].is_empty():
		_overrides[context_key].erase(action_key)
	if _overrides[context_key].is_empty():
		_overrides.erase(context_key)


func _slots(context_id: StringName, action_name: StringName) -> Dictionary:
	var by_action: Dictionary = _overrides.get(String(context_id), {})
	return by_action.get(String(action_name), {})


## Builds a fresh config from the overrides and hands it to GUIDE. A fresh remapper each time:
## `get_remappable_items` connects every item to it for good.
func _apply() -> void:
	var ids := InputContexts.ids()
	if ids.is_empty():
		return
	var contexts: Array[GUIDEMappingContext] = []
	for id in ids:
		contexts.append(InputContexts.context_for(id))
	var remapper := GUIDERemapper.new()
	remapper.initialize(contexts, null)
	for id in ids:
		for item in remapper.get_remappable_items(InputContexts.context_for(id)):
			var slots := _slots(id, item.action.name)
			if slots.has(str(item.index)):
				remapper.set_bound_input(item, InputBindingCodec.decode(slots[str(item.index)]))
	GuideInternals.apply_remapping_config(remapper.get_mapping_config())


## Structural clean-up of a stored payload's `bindings`: drops malformed contexts, actions, slots
## and inputs but keeps names this build does not know.
func _sanitize(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not raw is Dictionary:
		return out
	for context_key in raw:
		if not raw[context_key] is Dictionary:
			continue
		for action_key in raw[context_key]:
			if not raw[context_key][action_key] is Dictionary:
				continue
			for slot_key in raw[context_key][action_key]:
				var value: Variant = raw[context_key][action_key][slot_key]
				if not str(slot_key).is_valid_int() or (value != null and not InputBindingCodec.validate(value).is_empty()):
					continue
				if not out.has(str(context_key)):
					out[str(context_key)] = {}
				if not out[str(context_key)].has(str(action_key)):
					out[str(context_key)][str(action_key)] = {}
				out[str(context_key)][str(action_key)][str(slot_key)] = value
	return out
