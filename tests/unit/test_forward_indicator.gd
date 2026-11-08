extends GutTest
## Tests for forward indicator (camera-relative direction arrow).

var ball_scene: PackedScene
var main_scene: PackedScene


func before_all() -> void:
	ball_scene = load("res://scenes/ball/ball.tscn")
	main_scene = load("res://main.tscn")


## Architecture Tests - Indicator should be sibling, not child
func test_forward_indicator_not_child_of_ball() -> void:
	var ball := ball_scene.instantiate()
	add_child_autofree(ball)
	
	await get_tree().process_frame
	
	var indicator := ball.get_node_or_null("ForwardIndicator")
	assert_null(indicator, "ForwardIndicator should NOT be a child of Ball (should be sibling in scene)")


func test_forward_indicator_exists_in_main_scene() -> void:
	var scene := main_scene.instantiate()
	add_child_autofree(scene)
	
	await get_tree().process_frame
	
	var indicator := scene.get_node_or_null("ForwardIndicator")
	assert_not_null(indicator, "ForwardIndicator should exist as sibling in main scene")


## Behavior Tests - Indicator should stay flat on ground
func test_forward_indicator_stays_flat_on_ground() -> void:
	var test_scene := Node3D.new()
	add_child_autofree(test_scene)
	
	var ball := ball_scene.instantiate()
	test_scene.add_child(ball)
	ball.global_position = Vector3(0, 2, 0)
	
	# Create indicator as sibling
	var ForwardIndicatorScript = load("res://scripts/ball/forward_indicator.gd")
	var indicator := Node3D.new()
	indicator.set_script(ForwardIndicatorScript)
	test_scene.add_child(indicator)
	indicator.ball_path = "../Ball"
	
	# Let indicator initialize
	await wait_frames(5)
	
	# Rotate the ball in various ways
	ball.rotate_x(deg_to_rad(45))
	ball.rotate_z(deg_to_rad(30))
	
	await wait_frames(10)
	
	# Indicator should stay flat (only Y rotation allowed)
	assert_almost_eq(indicator.rotation.x, 0.0, 0.01, "Indicator X rotation should be 0 (stay flat)")
	assert_almost_eq(indicator.rotation.z, 0.0, 0.01, "Indicator Z rotation should be 0 (stay flat)")


func test_forward_indicator_has_ball_path_export() -> void:
	var ForwardIndicatorScript = load("res://scripts/ball/forward_indicator.gd")
	var indicator := Node3D.new()
	add_child_autofree(indicator)
	indicator.set_script(ForwardIndicatorScript)
	
	await get_tree().process_frame
	
	var property_list := indicator.get_property_list()
	var has_ball_path := false
	for prop in property_list:
		if prop.name == "ball_path":
			has_ball_path = true
			break
	
	assert_true(has_ball_path, "ForwardIndicator should have ball_path export")
