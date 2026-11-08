extends Node3D
## Keyboard-driven harness for DimensionState. Polls raw keys on purpose: this scene stays out of
## GUIDE and InputManager. Wall-clock delta is used only here, never inside the core.

const BAR_WIDTH := 20
const MAX_LOG_LINES := 12
const SPEEDS: Array[float] = [0.0, 1.0, 10.0, 60.0]

const BOSS_KEYS := {
	KEY_B: &"generic_boss",
	KEY_Q: &"super_cop",
	KEY_W: &"blue_devil",
	KEY_E: &"pirate_skeleton",
	KEY_R: &"dystopian_hunter",
	KEY_T: &"baron_samedi",
}

const FLAG_KEYS := {
	KEY_Z: &"torch_lit",
	KEY_X: &"spooky_moon",
	KEY_C: &"lake_frozen",
	KEY_V: &"power_restored",
	KEY_A: &"under_time_limit",
	KEY_S: &"dam_broken",
	KEY_D: &"garden_tended",
}

const HELP := """keys:
 1 / 3  previous / next dimension     0  reset to base     K  die (lose a plane)
 B  generic boss   Q super_cop  W blue_devil  E pirate_skeleton  R dystopian_hunter  T baron_samedi
 Z torch_lit  X spooky_moon  C lake_frozen  V power_restored  A under_time_limit  S dam_broken  D garden_tended  (toggle)
 L  cycle active dimension's lock     Y  switch active dimension to a variant
 [  +1s   ]  +10s   \\  +60s     Tab  realtime speed (0 / 1 / 10 / 60)     N  new run"""

var state: DimensionState
var rules: DimensionRules
var speed_index: int = 1
var run_seed: int = 1

var _log_lines: Array[String] = []
@onready var _readout: Label = %Readout


func _ready() -> void:
	_subscribe()
	new_run()


func _exit_tree() -> void:
	EventBus.unsubscribe(DimensionUnlocked, _on_unlocked)
	EventBus.unsubscribe(DimensionSwitched, _on_switched)
	EventBus.unsubscribe(DimensionLost, _on_lost)
	EventBus.unsubscribe(ErosionWarning, _on_warning)
	EventBus.unsubscribe(DimensionRunEnded, _on_run_ended)


func _process(delta: float) -> void:
	state.tick(delta * SPEEDS[speed_index])
	_refresh_readout()


func _unhandled_input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if key_event and key_event.pressed and not key_event.echo:
		press_key(key_event.keycode)


func new_run() -> void:
	rules = DimensionRules.new()
	run_seed += 1
	state = DimensionState.new(DimensionCatalog.build_default(), rules, run_seed)
	_log_lines.clear()
	_log("new run, seed %d" % run_seed)
	_refresh_readout()


func press_key(keycode: Key) -> void:
	if BOSS_KEYS.has(keycode):
		state.record_boss_kill(BOSS_KEYS[keycode])
		_log("boss killed: %s" % BOSS_KEYS[keycode])
	elif FLAG_KEYS.has(keycode):
		_toggle_flag(FLAG_KEYS[keycode])
	else:
		_press_control_key(keycode)
	_refresh_readout()


func _press_control_key(keycode: Key) -> void:
	match keycode:
		KEY_1:
			state.switch_relative(-1)
		KEY_3:
			state.switch_relative(1)
		KEY_0:
			state.reset_to_base()
		KEY_K:
			state.lose_plane()
		KEY_L:
			_log("cycle lock %s: %s" % [state.active_id, state.cycle_lock(state.active_id)])
		KEY_Y:
			_switch_active_to_variant()
		KEY_BRACKETLEFT:
			state.tick(1.0)
		KEY_BRACKETRIGHT:
			state.tick(10.0)
		KEY_BACKSLASH:
			state.tick(60.0)
		KEY_TAB:
			speed_index = (speed_index + 1) % SPEEDS.size()
		KEY_N:
			new_run()


func _toggle_flag(flag_id: StringName) -> void:
	var now_set := not state.progress.has_world_flag(flag_id)
	state.set_world_condition(flag_id, now_set)
	_log("world %s = %s" % [flag_id, now_set])


func _switch_active_to_variant() -> void:
	var root := state.catalog.root_of(state.active_id)
	for variant in state.catalog.variants_of(root):
		if state.switch_variant(state.active_id, variant.id):
			_log("variant: %s" % variant.id)
			return
	_log("no variant available (needs its world condition?)")


func _subscribe() -> void:
	EventBus.subscribe(DimensionUnlocked, _on_unlocked)
	EventBus.subscribe(DimensionSwitched, _on_switched)
	EventBus.subscribe(DimensionLost, _on_lost)
	EventBus.subscribe(ErosionWarning, _on_warning)
	EventBus.subscribe(DimensionRunEnded, _on_run_ended)


func _on_unlocked(event: DimensionUnlocked) -> void:
	_log("UNLOCKED %s via %s (%s); eliminated %s" % [
		event.dimension_id, event.lock_id, event.signature, event.eliminated_lock_ids])


func _on_switched(event: DimensionSwitched) -> void:
	_log("switched %s -> %s (%s)" % [event.from_id, event.to_id, DimensionSwitched.Reason.keys()[event.reason]])


func _on_lost(event: DimensionLost) -> void:
	_log("LOST %s (%s), lives left %d" % [
		event.dimension_id, DimensionLost.Reason.keys()[event.reason], event.lives_remaining])


func _on_warning(event: ErosionWarning) -> void:
	_log("WARNING %s eroded %d%%" % [event.dimension_id, int(event.erosion * 100.0)])


func _on_run_ended(_event: DimensionRunEnded) -> void:
	_log("RUN ENDED")


func _log(line: String) -> void:
	_log_lines.append("[%6.1f] %s" % [state.elapsed if state else 0.0, line])
	if _log_lines.size() > MAX_LOG_LINES:
		_log_lines.pop_front()


func _refresh_readout() -> void:
	if _readout:
		_readout.text = build_readout()


func build_readout() -> String:
	var lines: Array[String] = []
	lines.append("DIMENSION DEBUG   t=%.1fs   speed x%s   seed %d%s" % [
		state.elapsed, str(SPEEDS[speed_index]), run_seed, "   GAME OVER" if state.is_game_over else ""])
	lines.append("lives %d   complexity %d   abilities %s   mechanics %s" % [
		state.lives(), state.total_complexity(), state.abilities(), state.mechanics()])
	lines.append("attempt kills %s   world flags %s" % [state.progress.boss_kills, state.progress.world_flags.keys()])
	lines.append("")
	lines.append("STACK (top first)")
	for index in range(state.stack.size() - 1, -1, -1):
		lines.append(_stack_line(state.stack[index]))
	lines.append("")
	lines.append("LOCKED")
	for dimension: DimensionDef in state.catalog.dimensions.values():
		if not dimension.is_variant() and not state.is_unlocked(dimension.id) and dimension.id != DimensionCatalog.BASE_ID:
			lines.append(_locked_line(dimension))
	lines.append("")
	lines.append("eliminated: %s" % [state.eliminated_locks])
	lines.append("")
	lines.append_array(_log_lines)
	lines.append("")
	lines.append(HELP)
	return "\n".join(lines)


func _stack_line(dimension_id: StringName) -> String:
	var marker := ">" if dimension_id == state.active_id else " "
	var line := "%s %-22s" % [marker, dimension_id]
	if dimension_id == DimensionCatalog.BASE_ID:
		return line
	var erosion := state.erosion_of(dimension_id)
	var filled := int(round(erosion * BAR_WIDTH))
	line += " tier %d  [%s%s] %3d%%" % [
		state.content_tier(dimension_id), "#".repeat(filled), ".".repeat(BAR_WIDTH - filled), int(erosion * 100.0)]
	if state.at_risk().has(dimension_id):
		line += "  AT RISK"
	return line


func _locked_line(dimension: DimensionDef) -> String:
	var parts: Array[String] = []
	for lock in state.locks_remaining_for(dimension.id):
		parts.append("%s(%s)" % [lock.id, lock.signature()])
	var detail := ", ".join(parts) if not parts.is_empty() else "NO LOCKS LEFT"
	return "  %-22s %s" % [dimension.id, detail]
