class_name DebugKeys
extends RefCounted
## Single source of truth for dev-only keys. Raw keys, never GUIDE: gameplay input stays GUIDE-based.
## `tests/unit/test_debug_keys.gd` fails if two entries share a key, or an entry shares one with a GUIDE
## binding or a reserved key. Scenes opened by these keys have their own local keys, listed in their own
## header comment.
##
## Overlay scenes open as `UiOverlay` panels through `SandboxOverlays` and close on the same key or Esc.
## World scenes replace the current scene.

const HELP_KEY := KEY_0

const HELP_SCENE := "res://scenes/dev/debug_help.tscn"

enum Kind { OVERLAY, WORLD, ACTION }


## id -> {key, kind, scene (overlay and world only), text}. Order is the order of the help overlay.
static func entries() -> Dictionary:
	return {
		&"help": _entry(HELP_KEY, Kind.OVERLAY, HELP_SCENE, "This key table (overlay)"),
		&"wave": _entry(KEY_9, Kind.ACTION, "", "Set off the wave machine (sandbox)"),
		&"spawn_1": _entry(KEY_1, Kind.ACTION, "", "Spawn a thug (Alt: larger; sandbox)"),
		&"spawn_2": _entry(KEY_2, Kind.ACTION, "", "Spawn a shieldman (Alt: larger; sandbox)"),
		&"spawn_3": _entry(KEY_3, Kind.ACTION, "", "Spawn spearman and brute (Alt: larger; sandbox)"),
		&"spawn_4": _entry(KEY_4, Kind.ACTION, "", "Spawn netter, veles, laquearius (Alt: larger; sandbox)"),
		&"spawn_5": _entry(KEY_5, Kind.ACTION, "", "Spawn thug, shieldman, scissor, basher (Alt: larger; sandbox)"),
		&"spawn_clear": _entry(KEY_6, Kind.ACTION, "", "Clear the water of fighters (sandbox)"),
	}


## Keys other systems own; a debug key may not sit on one.
static func reserved() -> Dictionary:
	return {}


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


## One line per entry for the help overlay.
static func help_text() -> String:
	var lines: Array[String] = ["DEV KEYS", ""]
	var all := entries()
	for id: StringName in all:
		lines.append("%-6s %s" % [key_label(all[id].key), all[id].text])
	lines.append("")
	lines.append("Gameplay (GUIDE): WASD walk, Q/E turn the camera, mouse moves the chain hand, left click spin / launch, Esc pause")
	lines.append("Tab: tuning menu     Esc or the same key closes an overlay")
	return "\n".join(lines)


static func _entry(key: Key, kind: Kind, scene: String, text: String) -> Dictionary:
	return {"key": key, "kind": kind, "scene": scene, "text": text}


static func matches(event: InputEvent, keycode: Key) -> bool:
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return false
	return key_event.keycode == keycode or key_event.physical_keycode == keycode
