class_name WreckingRig
extends Node3D
## The player's chain hand, the wrecking ball and its chain. Owns a `SwingSim`. The hand is raised
## above the right shoulder and moves across the walker's tangent plane (`move_hand`, mouse pixels),
## clamped to arm reach; spinning orbits the ball around wherever the hand is. Everything here is
## world space (`top_level`): the sim writes the ball on physics ticks, the chain and arm are laid
## out per rendered frame from interpolated transforms.

const SHOULDER_HEIGHT := 1.45
const SHOULDER_SIDE := 0.22
const HAND_RAISE := 0.55
const CHAIN_LINK_PITCH := 0.19
const MAX_CHAIN_LINKS := 80
const SPIKE_COUNT := 18
const SPIN_SPOOL_SECONDS := 0.9
## Without the mace the chain hand hangs relaxed at the hip, mirroring the off hand's rest.
const UNARMED_HAND_HEIGHT := 0.9
const UNARMED_HAND_SIDE := 0.32
const UNARMED_HAND_FORWARD := 0.06
## Seconds for the hand to come up from the hip when the mace is taken up.
const RAISE_SECONDS := 0.45

@export var arm_reach := 0.85
@export var hand_meters_per_pixel := 0.005
@export var ball_radius := 0.5
@export var spike_length := 0.22
## During the sweep the hand stays put and vertical input tips the sweep plane instead.
@export var tilt_radians_per_pixel := 0.006
@export var tilt_radians_per_second := 2.5

var walker: RaftWalker
var sim := SwingSim.new()
## Metres: x toward the walker's right, y toward its facing.
var hand_offset := Vector2(0.0, 0.2)
## False until the mace is picked up: no ball or chain, no swing, no hits, a relaxed hand.
var equipped := true

var _raise := 1.0
var _ball: MeshInstance3D
var _hand_marker: Node3D
var _chain: MultiMeshInstance3D
var _arm: MeshInstance3D


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	sim.flail_length = 1.45
	_build_visuals()


func attach(new_walker: RaftWalker) -> void:
	walker = new_walker
	var hand := hand_position()
	sim.reset(hand, hand + walker.facing() * 0.6 - walker.up() * 1.3)
	_hand_marker.global_position = hand
	_ball.global_position = sim.ball_position
	_hand_marker.reset_physics_interpolation()
	_ball.reset_physics_interpolation()


## Mouse pixels this frame: moves the hand, or tips the sweep during a launch.
func move_hand(pixels: Vector2) -> void:
	if sim.mode == SwingSim.Mode.FLIGHT:
		sim.tilt_sweep(-pixels.y * tilt_radians_per_pixel)
		return
	set_hand_offset(hand_offset + Vector2(pixels.x, -pixels.y) * hand_meters_per_pixel * _arm_factor())


## Right-stick deflection (y toward the player): places the hand inside arm reach, or tips the
## sweep at a rate during a launch. A centred stick leaves the hand where it is.
func steer_hand(stick: Vector2, delta: float) -> void:
	if stick == Vector2.ZERO:
		return
	if sim.mode == SwingSim.Mode.FLIGHT:
		sim.tilt_sweep(-stick.y * tilt_radians_per_second * delta)
		return
	set_hand_offset(Vector2(stick.x, -stick.y).limit_length(1.0) * arm_reach * _arm_factor())


func set_hand_offset(offset: Vector2) -> void:
	hand_offset = offset.limit_length(arm_reach * _arm_factor())


## A wounded chain arm (the walker's `Wounds`) moves the hand more slowly and less far.
func _arm_factor() -> float:
	return walker.wounds.chain_arm_factor() if walker != null else 1.0


func press_swing() -> void:
	if equipped:
		sim.press()


## Takes the mace up (or puts it away): the ball and chain show, the hand rises from the hip and
## the ball hangs from it fresh. `instantly` skips the rise.
func set_equipped(on: bool, instantly: bool = false) -> void:
	equipped = on
	_raise = 1.0 if on and instantly else 0.0
	if _ball == null:
		return
	_ball.visible = on
	_chain.visible = on
	if walker == null:
		return
	var hand := hand_position()
	sim.reset(hand, hand + walker.facing() * 0.6 - walker.up() * 1.3)
	_hand_marker.global_position = hand
	_ball.global_position = sim.ball_position
	_hand_marker.reset_physics_interpolation()
	_ball.reset_physics_interpolation()


## What the ball touches with: the ball plus most of a spike.
func contact_radius() -> float:
	return ball_radius + spike_length * 0.6


func ball_position() -> Vector3:
	return sim.ball_position


## The chain's pull on the hand: toward the ball, as hard as the ball's mass times its speed
## around the hand squared over the chain's length (zero while it hangs slack).
func pull() -> Vector3:
	var offset := sim.ball_position - hand_position()
	var distance := offset.length()
	if distance < 1e-3:
		return Vector3.ZERO
	var outward := offset / distance
	var around := sim.ball_velocity - outward * sim.ball_velocity.dot(outward)
	return outward * BallHits.BALL_MASS * around.length_squared() / maxf(distance, 0.5)


## The node at the chain hand (IK target for a character's arm).
func hand_marker() -> Node3D:
	return _hand_marker


func set_stand_in_arm_visible(shown: bool) -> void:
	_arm.visible = shown


func shoulder_position() -> Vector3:
	return walker.global_position + walker.up() * SHOULDER_HEIGHT + walker.right() * SHOULDER_SIDE


func hand_position() -> Vector3:
	var raised := shoulder_position() + walker.up() * HAND_RAISE + walker.right() * hand_offset.x + walker.facing() * hand_offset.y
	if _raise >= 1.0:
		return raised
	var at_hip := walker.global_position + walker.up() * UNARMED_HAND_HEIGHT + walker.right() * UNARMED_HAND_SIDE + walker.facing() * UNARMED_HAND_FORWARD
	return at_hip.lerp(raised, smoothstep(0.0, 1.0, _raise))


func _physics_process(delta: float) -> void:
	if walker == null or walker.raft == null:
		return
	_raise = move_toward(_raise, 1.0 if equipped else 0.0, delta / RAISE_SECONDS)
	var hand := hand_position()
	sim.spin_spool_seconds = SPIN_SPOOL_SECONDS / _arm_factor()
	sim.aim_wander_degrees = walker.wounds.aim_wander_degrees()
	sim.step(BoardedSlowMotion.hero_delta(delta), hand, walker.raft.center(), walker.facing())
	_hand_marker.global_position = hand
	_ball.global_transform = Transform3D(_ball_basis(hand, sim.ball_position), sim.ball_position)


func _process(_delta: float) -> void:
	if walker == null:
		return
	var hand := _hand_marker.get_global_transform_interpolated().origin
	var ball_transform := _ball.get_global_transform_interpolated()
	var walker_transform := walker.get_global_transform_interpolated()
	var shoulder := walker_transform.origin + walker_transform.basis.y * SHOULDER_HEIGHT + walker_transform.basis.x * SHOULDER_SIDE
	_layout_arm(shoulder, hand)
	_layout_chain(hand, ball_transform.origin + ball_transform.basis.y * ball_radius * 0.95)


func _ball_basis(hand: Vector3, ball: Vector3) -> Basis:
	var toward_hand := (hand - ball).normalized() if hand.distance_squared_to(ball) > 1e-6 else Vector3.UP
	var side := toward_hand.cross(Vector3.FORWARD if absf(toward_hand.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT).normalized()
	return Basis(side, toward_hand, side.cross(toward_hand)).orthonormalized()


func _layout_arm(shoulder: Vector3, hand: Vector3) -> void:
	var span := hand - shoulder
	var length := span.length()
	if length < 1e-4:
		return
	var axis := span / length
	var side := axis.cross(Vector3.FORWARD if absf(axis.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT).normalized()
	var arm_basis := Basis(side, axis * length, side.cross(axis))
	_arm.global_transform = Transform3D(arm_basis, shoulder + span * 0.5)


func _layout_chain(hand: Vector3, ball_eye: Vector3) -> void:
	var span := ball_eye - hand
	var distance := span.length()
	if distance < 1e-3:
		_chain.multimesh.visible_instance_count = 0
		return
	var slack_length := distance if sim.mode == SwingSim.Mode.FLIGHT else clampf(sim.chain_length, distance, distance * 1.25)
	var sag := 0.5 * sqrt(maxf(slack_length * slack_length - distance * distance, 0.0))
	var middle := hand + span * 0.5
	var down := (walker.raft.center() - middle).normalized() if walker.raft != null else Vector3.DOWN
	var control := middle + down * sag
	var count := clampi(int(slack_length / CHAIN_LINK_PITCH), 2, MAX_CHAIN_LINKS)
	var reference := down.cross(span / distance)
	if reference.length_squared() < 1e-6:
		reference = Vector3.RIGHT
	reference = reference.normalized()
	for index in count:
		var t := (float(index) + 0.5) / float(count)
		var point := _bezier(hand, control, ball_eye, t)
		var along := _bezier_tangent(hand, control, ball_eye, t).normalized()
		var ring_axis := along.cross(reference).normalized()
		if index % 2 == 1:
			ring_axis = along.cross(ring_axis).normalized()
		var third := along.cross(ring_axis)
		_chain.multimesh.set_instance_transform(index, Transform3D(Basis(along * 1.45, ring_axis, third), point))
	_chain.multimesh.visible_instance_count = count


static func _bezier(start: Vector3, control: Vector3, end: Vector3, t: float) -> Vector3:
	var inverse := 1.0 - t
	return start * inverse * inverse + control * 2.0 * inverse * t + end * t * t


static func _bezier_tangent(start: Vector3, control: Vector3, end: Vector3, t: float) -> Vector3:
	return (control - start) * 2.0 * (1.0 - t) + (end - control) * 2.0 * t


func _build_visuals() -> void:
	_hand_marker = Node3D.new()
	_hand_marker.name = "Hand"
	add_child(_hand_marker)

	_ball = MeshInstance3D.new()
	_ball.name = "WreckingBall"
	var sphere := SphereMesh.new()
	sphere.radius = ball_radius
	sphere.height = ball_radius * 2.0
	sphere.radial_segments = 48
	sphere.rings = 24
	_ball.mesh = sphere
	_ball.material_override = _iron_material()
	add_child(_ball)
	SwingTrail.attach(_ball)
	var eye := MeshInstance3D.new()
	var eye_mesh := TorusMesh.new()
	eye_mesh.inner_radius = 0.07
	eye_mesh.outer_radius = 0.15
	eye.mesh = eye_mesh
	eye.material_override = _steel_material()
	eye.transform = Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0.0, ball_radius + 0.08, 0.0))
	_ball.add_child(eye)
	var band := MeshInstance3D.new()
	var band_mesh := TorusMesh.new()
	band_mesh.inner_radius = ball_radius * 0.97
	band_mesh.outer_radius = ball_radius * 1.05
	band_mesh.rings = 48
	band.mesh = band_mesh
	band.material_override = _steel_material()
	_ball.add_child(band)
	_add_spikes()

	var link_mesh := TorusMesh.new()
	link_mesh.inner_radius = 0.045
	link_mesh.outer_radius = 0.095
	link_mesh.rings = 12
	link_mesh.ring_segments = 6
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = link_mesh
	multimesh.instance_count = MAX_CHAIN_LINKS
	multimesh.visible_instance_count = 0
	_chain = MultiMeshInstance3D.new()
	_chain.name = "Chain"
	_chain.multimesh = multimesh
	_chain.material_override = _steel_material()
	_chain.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_chain.extra_cull_margin = 16.0
	add_child(_chain)

	_arm = MeshInstance3D.new()
	_arm.name = "ChainArm"
	var arm_mesh := CapsuleMesh.new()
	arm_mesh.radius = 0.07
	arm_mesh.height = 1.0
	_arm.mesh = arm_mesh
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.62, 0.42, 0.3)
	skin.roughness = 0.6
	_arm.material_override = skin
	_arm.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_arm)


## Conical iron spikes spread evenly over the ball (a Fibonacci sphere), clear of the eye on top.
func _add_spikes() -> void:
	var spike_mesh := CylinderMesh.new()
	spike_mesh.top_radius = 0.0
	spike_mesh.bottom_radius = 0.075
	spike_mesh.height = spike_length + 0.06
	spike_mesh.radial_segments = 8
	spike_mesh.rings = 1
	var material := _steel_material()
	var golden := PI * (3.0 - sqrt(5.0))
	for index in SPIKE_COUNT:
		var y := 1.0 - 2.0 * (float(index) + 0.5) / float(SPIKE_COUNT)
		if y > 0.85:
			continue
		var ring := sqrt(1.0 - y * y)
		var direction := Vector3(cos(golden * index) * ring, y, sin(golden * index) * ring)
		var spike := MeshInstance3D.new()
		spike.name = "Spike%d" % index
		spike.mesh = spike_mesh
		spike.material_override = material
		var side := direction.cross(Vector3.FORWARD if absf(direction.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT).normalized()
		var spike_basis := Basis(side, direction, side.cross(direction))
		spike.transform = Transform3D(spike_basis, direction * (ball_radius + spike_mesh.height * 0.5 - 0.04))
		_ball.add_child(spike)


static func _iron_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.11, 0.105, 0.1)
	material.metallic = 0.85
	material.roughness = 0.42
	var noise := FastNoiseLite.new()
	noise.frequency = 0.08
	var roughness_texture := NoiseTexture2D.new()
	roughness_texture.noise = noise
	roughness_texture.seamless = true
	material.roughness_texture = roughness_texture
	material.rim_enabled = true
	material.rim = 0.25
	return material


static func _steel_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.52, 0.52, 0.54)
	material.metallic = 1.0
	material.roughness = 0.32
	return material
