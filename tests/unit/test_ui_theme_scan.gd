extends GutTest
## Guard (b): UI text gets its look from the theme and nothing else. No theme overrides, no literal
## colours or sizes on UI text, outside the generator and the allowlist below. An allowlist entry
## needs a reason a reviewer can disagree with.

const SCAN_ROOTS: Array[String] = ["res://scenes", "res://scripts", "res://autoload", "res://main.tscn"]

const ALLOWLIST := {
	"res://scripts/ui/world_label.gd": "Label3D sizes are texture pixels, scaled from the theme size; colours come from UiColors",
	"res://scripts/ball/ball.gd": "mentions a Label3D; its only literal is the climb-boost VFX tint, not text",
}

const UI_NODE_TYPES: Array[String] = [
	"Label", "Label3D", "RichTextLabel", "Button", "CheckBox", "CheckButton", "OptionButton", "LineEdit",
	"TextEdit", "ItemList", "Tree", "TabContainer", "ProgressBar", "ColorRect", "Panel", "PanelContainer",
	"HSlider", "VSlider",
]
const UI_CLASS_HINTS: Array[String] = [
	"Label", "Button", "LineEdit", "TextEdit", "ItemList", "RichText", "DevReadout", "HudReadout", "UiPanel",
	"CheckBox",
]

var _theme_override_line := RegEx.create_from_string("^theme_override_\\w+/")
var _node_header := RegEx.create_from_string("^\\[node name=\"[^\"]*\"(?: type=\"(\\w+)\")?")
var _gd_override_call := RegEx.create_from_string("add_theme_\\w+_override|\\bfont_size\\s*=|outline_size\\s*=|outline_modulate\\s*=|LabelSettings")
var _gd_literal_colour := RegEx.create_from_string("Color\\(|Color8\\(|Color\\.[A-Z][A-Z_]+")


func test_no_scene_overrides_the_theme_or_hardcodes_ui_colours() -> void:
	var offences := _scan_scenes()
	assert_eq(offences, [], "scene offences:\n" + "\n".join(offences))


func test_no_script_overrides_the_theme_or_hardcodes_ui_colours() -> void:
	var offences := _scan_scripts()
	assert_eq(offences, [], "script offences:\n" + "\n".join(offences))


func test_every_allowlist_entry_has_a_reason_and_still_exists() -> void:
	for path: String in ALLOWLIST:
		assert_true(FileAccess.file_exists(path), "%s is allowlisted but missing" % path)
		assert_gt(String(ALLOWLIST[path]).length(), 20, "%s needs a real reason" % path)


func test_the_scanner_catches_an_override() -> void:
	var scene_text := "[node name=\"X\" type=\"Label\" parent=\".\"]\ntheme_override_colors/font_color = Color(1, 0, 0, 1)\n"
	assert_eq(_scan_scene_text("res://fake.tscn", scene_text).size(), 1)
	var script_text := "extends Label\nfunc f():\n\tadd_theme_color_override(\"font_color\", Color.YELLOW)\n"
	assert_eq(_scan_script_text("res://fake.gd", script_text).size(), 1)
	assert_eq(_scan_script_text("res://fake.gd", "extends Node\nvar tint := Color(1, 0, 0)\n").size(), 0, "non-UI scripts are not scanned")


func _scan_scenes() -> Array[String]:
	var offences: Array[String] = []
	for path in _files_with_suffix(".tscn"):
		if not ALLOWLIST.has(path):
			offences.append_array(_scan_scene_text(path, FileAccess.get_file_as_string(path)))
	return offences


func _scan_scripts() -> Array[String]:
	var offences: Array[String] = []
	for path in _files_with_suffix(".gd"):
		if not ALLOWLIST.has(path):
			offences.append_array(_scan_script_text(path, FileAccess.get_file_as_string(path)))
	return offences


func _scan_scene_text(path: String, text: String) -> Array[String]:
	var offences: Array[String] = []
	var in_node := false
	var node_type := ""
	var line_number := 0
	for line in text.split("\n"):
		line_number += 1
		if line.begins_with("["):
			var header := _node_header.search(line)
			in_node = header != null
			node_type = header.get_string(1) if header != null else ""
			continue
		if not in_node:
			continue
		if _theme_override_line.search(line) != null:
			offences.append("%s:%d %s" % [path, line_number, line])
		elif (node_type == "" or UI_NODE_TYPES.has(node_type)) and (line.contains("Color(") or line.begins_with("font_size") or line.begins_with("outline_size")):
			offences.append("%s:%d %s" % [path, line_number, line])
	return offences


func _scan_script_text(path: String, text: String) -> Array[String]:
	var offences: Array[String] = []
	if not _mentions_ui_text(text):
		return offences
	var line_number := 0
	for line in text.split("\n"):
		line_number += 1
		var code := line.strip_edges()
		if code.begins_with("#"):
			continue
		if _gd_override_call.search(code) != null or _gd_literal_colour.search(code) != null:
			offences.append("%s:%d %s" % [path, line_number, code])
	return offences


func _mentions_ui_text(text: String) -> bool:
	for hint in UI_CLASS_HINTS:
		if text.contains(hint):
			return true
	return false


func _files_with_suffix(suffix: String) -> Array[String]:
	var files: Array[String] = []
	for root in SCAN_ROOTS:
		if root.ends_with(".tscn") or root.ends_with(".gd"):
			if root.ends_with(suffix):
				files.append(root)
		else:
			_collect(root, suffix, files)
	return files


func _collect(directory: String, suffix: String, files: Array[String]) -> void:
	for file in DirAccess.get_files_at(directory):
		if file.ends_with(suffix):
			files.append("%s/%s" % [directory, file])
	for sub in DirAccess.get_directories_at(directory):
		_collect("%s/%s" % [directory, sub], suffix, files)
