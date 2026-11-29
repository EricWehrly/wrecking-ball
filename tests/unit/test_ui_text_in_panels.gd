extends GutTest
## Guard (c): all UI text sits inside a UiPanel (the base of DevReadout, HudReadout and the overlay
## panel), so it always has a known background. Covers every dev scene, every UI scene and the hub.

const SCENE_DIRS: Array[String] = ["res://scenes/dev", "res://scenes/ui"]
const EXTRA_SCENES: Array[String] = ["res://scenes/levels/raft_sandbox.tscn"]
const TEXT_TYPES: Array[String] = [
	"Label", "RichTextLabel", "Button", "LineEdit", "TextEdit", "ItemList", "Tree", "TabContainer",
]
## Scenes that are bases or contain no text on their own, or are fragments only ever instanced
## inside a scanned scene (the controls tab sits in settings_panel.tscn, whose scan reaches it).
const SKIP: Array[String] = [
	"res://scenes/ui/ui_panel.tscn",
	"res://scenes/ui/ui_overlay.tscn",
	"res://scenes/ui/controls_tab.tscn",
]


func test_every_text_control_is_inside_a_ui_panel() -> void:
	var checked := 0
	for path in _scene_paths():
		var root := (load(path) as PackedScene).instantiate()
		add_child_autofree(root)
		await get_tree().process_frame
		for node in _text_controls(root):
			checked += 1
			assert_not_null(_panel_above(node), "%s: %s is text outside a UiPanel" % [path, root.get_path_to(node)])
	assert_gt(checked, 10, "the scan found the text controls")


func test_the_check_rejects_bare_text() -> void:
	var holder := Control.new()
	var bare := Label.new()
	holder.add_child(bare)
	add_child_autofree(holder)
	assert_null(_panel_above(bare))
	var panel := UiPanel.new()
	var inside := Label.new()
	panel.add_child(inside)
	add_child_autofree(panel)
	assert_not_null(_panel_above(inside))


func _panel_above(node: Node) -> UiPanel:
	var cursor := node.get_parent()
	while cursor != null:
		if cursor is UiPanel:
			return cursor
		cursor = cursor.get_parent()
	return null


func _text_controls(root: Node) -> Array[Node]:
	var found: Array[Node] = []
	var all: Array[Node] = [root]
	all.append_array(root.find_children("*", "", true, false))
	for node in all:
		if node is Control and _is_text_type(node):
			found.append(node)
	return found


func _is_text_type(node: Node) -> bool:
	for type_name in TEXT_TYPES:
		if node.is_class(type_name):
			return true
	return false


func _scene_paths() -> Array[String]:
	var paths: Array[String] = []
	for directory in SCENE_DIRS:
		for file in DirAccess.get_files_at(directory):
			var path := "%s/%s" % [directory, file]
			if file.ends_with(".tscn") and not SKIP.has(path):
				paths.append(path)
	paths.append_array(EXTRA_SCENES)
	return paths
