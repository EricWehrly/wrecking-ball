extends GutTest
## Unit tests for the control scheme resource and the InputManager adapter that holds the active one.

var scheme: ControlScheme


func before_each() -> void:
	scheme = ControlScheme.new()


func test_default_scheme_values() -> void:
	assert_eq(scheme.scheme_name, "Default")
	assert_eq(scheme.acceleration, 20.0)
	assert_eq(scheme.max_speed, 15.0)
	assert_eq(scheme.friction, 0.5)
	assert_eq(scheme.brake_force, 30.0)
	assert_eq(scheme.air_control, 0.3)
	assert_eq(scheme.control_mode, 0)


func test_preset_weighty_values() -> void:
	var weighty := scheme.get_preset_weighty()
	
	assert_eq(weighty.scheme_name, "Weighty")
	assert_eq(weighty.acceleration, 15.0)
	assert_eq(weighty.max_speed, 12.0)
	assert_eq(weighty.friction, 0.7)
	assert_eq(weighty.gravity_scale, 1.2)


func test_preset_floaty_values() -> void:
	var floaty := scheme.get_preset_floaty()
	
	assert_eq(floaty.scheme_name, "Floaty")
	assert_eq(floaty.acceleration, 25.0)
	assert_eq(floaty.max_speed, 20.0)
	assert_eq(floaty.friction, 0.3)
	assert_eq(floaty.gravity_scale, 0.8)


func test_preset_arcade_values() -> void:
	var arcade := scheme.get_preset_arcade()
	
	assert_eq(arcade.scheme_name, "Arcade")
	assert_eq(arcade.acceleration, 40.0)
	assert_eq(arcade.max_speed, 25.0)
	assert_eq(arcade.brake_force, 50.0)


func test_scheme_duplicate() -> void:
	scheme.scheme_name = "Original"
	scheme.acceleration = 42.0
	scheme.custom_bindings["test"] = ["value"]
	
	var copy := scheme.duplicate_scheme()
	
	assert_eq(copy.scheme_name, "Original (Copy)")
	assert_eq(copy.acceleration, 42.0)
	assert_true(copy.custom_bindings.has("test"))
	
	# Verify it's a true copy, not reference
	copy.acceleration = 100.0
	assert_eq(scheme.acceleration, 42.0, "Original should not be modified")


func test_control_mode_enum_values() -> void:
	scheme.control_mode = 0
	assert_eq(scheme.control_mode, 0, "Force mode")
	
	scheme.control_mode = 1
	assert_eq(scheme.control_mode, 1, "Velocity mode")
	
	scheme.control_mode = 2
	assert_eq(scheme.control_mode, 2, "Hybrid mode")
	
	scheme.control_mode = 3
	assert_eq(scheme.control_mode, 3, "Tank mode")


func test_parameter_ranges() -> void:
	# Test that parameters can be set to edge values
	scheme.acceleration = 5.0
	assert_eq(scheme.acceleration, 5.0, "Min acceleration")
	
	scheme.acceleration = 100.0
	assert_eq(scheme.acceleration, 100.0, "Max acceleration")
	
	scheme.friction = 0.0
	assert_eq(scheme.friction, 0.0, "Min friction")
	
	scheme.friction = 1.0
	assert_eq(scheme.friction, 1.0, "Max friction")


# InputManager autoload (the adapter the toolkit ball calls)
func test_replacing_the_scheme_raises_an_event() -> void:
	var original := InputManager.current_scheme
	var heard: Array[ControlSchemeChanged] = []
	var record := func(event: ControlSchemeChanged) -> void: heard.append(event)
	EventBus.subscribe(ControlSchemeChanged, record)
	var replacement := ControlScheme.new()
	InputManager.current_scheme = replacement
	EventBus.unsubscribe(ControlSchemeChanged, record)
	InputManager.current_scheme = original
	assert_eq(heard.size(), 1)
	assert_eq(heard[0].scheme, replacement)


func test_presets_replace_the_active_scheme() -> void:
	var original := InputManager.current_scheme
	InputManager.apply_preset(InputManager.PRESET_ARCADE)
	assert_eq(InputManager.current_scheme.scheme_name, "Arcade")
	InputManager.apply_preset("no such preset")
	assert_eq(InputManager.current_scheme.scheme_name, "Default")
	InputManager.current_scheme = original


func test_the_adapter_declares_no_signals() -> void:
	for entry in InputManager.get_signal_list():
		assert_false(entry.name in ["scheme_changed", "rebind_started", "rebind_completed", "rebind_cancelled"], "%s" % entry.name)
