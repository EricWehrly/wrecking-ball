class_name DebugKeys
extends RefCounted
## Single source of truth for the sandbox hub's dev-only keys (`main.tscn`). Raw keys, never GUIDE:
## gameplay input stays GUIDE-based. `tests/unit/test_debug_keys.gd` fails if two entries share a key,
## or an entry shares one with a GUIDE gameplay/menu binding or the reserved dimension-switch keys.
##
## Digits 5-0 are the hub's main switches (1-4 are the in-game item row; 1 and 3 are the dimension
## switch keys), then the digit row runs out and the rest are mnemonic letters or symbols.
## Scenes opened by these keys have their own local keys, listed in their own header comment.
##
## Overlay scenes (dimension debug, altar debug, help) open over the hub as `UiOverlay` panels and
## close on the same key or Esc: they have no world of their own, so nothing is lost by overlaying
## them. World scenes (first fight, track generator, gun spike) own a ball, rig and ground, so they
## replace the scene and `HOME` returns.

const DIMENSION_DEBUG_KEY := KEY_5
const ALTAR_DEBUG_KEY := KEY_6
const FIRST_FIGHT_KEY := KEY_7
const TRACK_GENERATOR_KEY := KEY_8
const GUN_SPIKE_KEY := KEY_9
const HELP_KEY := KEY_0

const WAVES_KEY := KEY_T
const HOLD_FIRE_KEY := KEY_F
const ADD_GUNS_KEY := KEY_EQUAL
const REMOVE_GUNS_KEY := KEY_MINUS
const NEW_TRACK_KEY := KEY_N
const RESTORE_BONDS_KEY := KEY_H
const RETURN_TO_HUB_KEY := KEY_HOME

const DIMENSION_PREVIOUS_KEY := KEY_1
const DIMENSION_NEXT_KEY := KEY_3

const GUN_STEP := 10

const DIMENSION_DEBUG_SCENE := "res://scenes/dev/dimension_debug.tscn"
const ALTAR_DEBUG_SCENE := "res://scenes/dev/altar_debug.tscn"
const HELP_SCENE := "res://scenes/dev/debug_help.tscn"
const FIRST_FIGHT_SCENE := "res://scenes/dev/first_fight.tscn"
const TRACK_GENERATOR_SCENE := "res://scenes/dev/track_gen_dev.tscn"
const GUN_SPIKE_SCENE := "res://scenes/dev/gun_spike.tscn"
const HUB_SCENE := "res://main.tscn"

enum Kind { OVERLAY, WORLD, ACTION }


## id -> {key, kind, scene (overlay and world only), text}. Order is the order of the help overlay.
static func entries() -> Dictionary:
	return {
		&"dimension_debug": _entry(DIMENSION_DEBUG_KEY, Kind.OVERLAY, DIMENSION_DEBUG_SCENE, "Dimension core debug (overlay)"),
		&"altar_debug": _entry(ALTAR_DEBUG_KEY, Kind.OVERLAY, ALTAR_DEBUG_SCENE, "Altar debug, parked (overlay)"),
		&"first_fight": _entry(FIRST_FIGHT_KEY, Kind.WORLD, FIRST_FIGHT_SCENE, "First-fight arena (scene)"),
		&"track_generator": _entry(TRACK_GENERATOR_KEY, Kind.WORLD, TRACK_GENERATOR_SCENE, "Track generator (scene)"),
		&"gun_spike": _entry(GUN_SPIKE_KEY, Kind.WORLD, GUN_SPIKE_SCENE, "Gun seam spike (scene)"),
		&"help": _entry(HELP_KEY, Kind.OVERLAY, HELP_SCENE, "This key table (overlay)"),
		&"waves": _entry(WAVES_KEY, Kind.ACTION, "", "Waves of enemies on / off"),
		&"hold_fire": _entry(HOLD_FIRE_KEY, Kind.ACTION, "", "Hold fire on / off"),
		&"add_guns": _entry(ADD_GUNS_KEY, Kind.ACTION, "", "Add %d guns" % GUN_STEP),
		&"remove_guns": _entry(REMOVE_GUNS_KEY, Kind.ACTION, "", "Remove %d guns" % GUN_STEP),
		&"new_track": _entry(NEW_TRACK_KEY, Kind.ACTION, "", "New track seed"),
		&"restore_bonds": _entry(RESTORE_BONDS_KEY, Kind.ACTION, "", "Restore every gun bond"),
		&"return_to_hub": _entry(RETURN_TO_HUB_KEY, Kind.ACTION, "", "Back to the hub (from a scene)"),
	}


## Keys other systems own; a hub key may not sit on one.
static func reserved() -> Dictionary:
	return {
		&"dimension_previous": DIMENSION_PREVIOUS_KEY,
		&"dimension_next": DIMENSION_NEXT_KEY,
	}


static func key_for(id: StringName) -> Key:
	return entries()[id].key


static func id_for_key(keycode: Key) -> StringName:
	var all := entries()
	for id: StringName in all:
		if all[id].key == keycode:
			return id
	return &""


static func key_label(keycode: Key) -> String:
	match keycode:
		KEY_EQUAL:
			return "="
		KEY_MINUS:
			return "-"
	return OS.get_keycode_string(keycode)


## One line per entry for the help overlay and `docs/UI_STANDARD.md`-style listings.
static func help_text() -> String:
	var lines: Array[String] = ["SANDBOX HUB KEYS", ""]
	var all := entries()
	for id: StringName in all:
		lines.append("%-6s %s" % [key_label(all[id].key), all[id].text])
	lines.append("")
	lines.append("Reserved: 1 / 3 dimension previous / next")
	lines.append("Gameplay (GUIDE): WASD move, Q/E or mouse look, Shift brake, Space jump, R reset, B build menu, Esc pause")
	lines.append("Tab: tuning menu     Esc or the same key closes an overlay")
	return "\n".join(lines)


static func _entry(key: Key, kind: Kind, scene: String, text: String) -> Dictionary:
	return {"key": key, "kind": kind, "scene": scene, "text": text}


static func matches(event: InputEvent, keycode: Key) -> bool:
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return false
	return key_event.keycode == keycode or key_event.physical_keycode == keycode
