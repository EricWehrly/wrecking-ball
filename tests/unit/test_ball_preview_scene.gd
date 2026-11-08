extends GutTest
## The ball look-dev scene boots, takes guns and exposes the shader tunables.

const SCENE := "res://scenes/ball/ball_preview.tscn"

var _preview: BallPreview


func before_each() -> void:
	_preview = load(SCENE).instantiate()
	add_child_autofree(_preview)


func after_each() -> void:
	EventBus.reset()


func test_boots_with_a_starter_set_of_guns() -> void:
	assert_gt(_preview._rig.attached_count(), 0)


func test_the_gun_keys_change_the_count() -> void:
	_preview.set_guns(0)
	assert_eq(_preview._rig.attached_count(), 0)
	_preview.set_guns(50)
	assert_eq(_preview._rig.attached_count(), 50)


func test_tunables_read_the_shader_default_and_take_a_new_value() -> void:
	assert_gt(_preview.tunable(&"bolt_gain"), 0.0)
	_preview.set_tunable(&"bolt_gain", 3.0)
	assert_eq(_preview.tunable(&"bolt_gain"), 3.0)
	_preview.set_tunable(&"bolt_gain", 1.8)
