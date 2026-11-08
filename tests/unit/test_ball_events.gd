extends GutTest

var ball: RigidBody3D
var bounced_events: Array[BallBounced] = []
var landed_events: Array[BallLanded] = []
var grounded_changed_events: Array[BallGroundedChanged] = []


func before_each() -> void:
	bounced_events.clear()
	landed_events.clear()
	grounded_changed_events.clear()
	ball = preload("res://scripts/ball/ball.gd").new()
	add_child_autofree(ball)
	ball.position = Vector3(0, 5, 0)
	EventBus.subscribe(BallBounced, _on_bounced)
	EventBus.subscribe(BallLanded, _on_landed)
	EventBus.subscribe(BallGroundedChanged, _on_grounded_changed)


func after_each() -> void:
	EventBus.reset()


func _on_bounced(event: BallBounced) -> void:
	bounced_events.append(event)


func _on_landed(event: BallLanded) -> void:
	landed_events.append(event)


func _on_grounded_changed(event: BallGroundedChanged) -> void:
	grounded_changed_events.append(event)


func test_bounced_event_emitted_on_apply_bounce() -> void:
	ball.apply_bounce("SUPER", 2.5, Vector3.UP)
	assert_eq(bounced_events.size(), 1)
	assert_eq(bounced_events[0].surface_type, "SUPER")
	assert_eq(bounced_events[0].intensity, 2.5)


func test_landed_event_emitted_when_grounded() -> void:
	ball.is_grounded = false
	ball.is_grounded = true
	assert_eq(landed_events.size(), 1)


func test_landed_event_not_emitted_when_already_grounded() -> void:
	ball.is_grounded = true
	landed_events.clear()
	ball.is_grounded = true
	assert_eq(landed_events.size(), 0)


func test_grounded_changed_event_emitted() -> void:
	ball.is_grounded = false
	grounded_changed_events.clear()
	ball.is_grounded = true
	assert_eq(grounded_changed_events.size(), 1)
	assert_true(grounded_changed_events[0].is_grounded)
