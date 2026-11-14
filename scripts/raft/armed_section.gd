class_name ArmedSection
extends Node3D
## A patch of iron spikes on a ball (a child of its RaftFrame, so it turns as the ball rolls).
## Moving spikes hurt whatever they sweep into: another ball (chipped, shaken, shoved away) or
## any fighter, its own rider included. Spikes that aren't moving against you don't: standing on
## a still section is safe, and rolling your ball well means keeping them off your feet.

const SPIKE_LENGTH := 0.45
## Half-angle of the spiked patch on the ball (radians).
const PATCH_ANGLE := deg_to_rad(22.0)
const SPIKE_COUNT := 9
## Slower than this against the target, the spikes only touch.
const HIT_SPEED := 1.2
## Mass behind a section's blow (hero masses): impulse = speed x this.
const SECTION_MASS := 4.0
## Share of the closing speed a fighter is shoved by.
const FIGHTER_SHOVE := 0.9
const COOLDOWN_SECONDS := 0.5
const LINKS_PER_IMPULSE := 1.0 / 6.0

## Raft-local direction of the patch's centre.
var local_direction := Vector3.RIGHT
var raft: RaftFrame

var _cooldowns := {}


## Arms `p_raft` with a spiked patch around `direction` (raft-local).
static func arm(p_raft: RaftFrame, direction: Vector3) -> ArmedSection:
	var section := ArmedSection.new()
	section.name = "ArmedSection"
	section.local_direction = direction.normalized()
	p_raft.add_child(section)
	return section


func _enter_tree() -> void:
	raft = get_parent() as RaftFrame
	if raft != null:
		raft.armed = self


func _exit_tree() -> void:
	if raft != null and raft.armed == self:
		raft.armed = null


func _ready() -> void:
	_build_spikes()


func _physics_process(delta: float) -> void:
	check(delta)


## Whether its spikes struck `target` within the last `COOLDOWN_SECONDS`.
func recently_struck(target: Node) -> bool:
	return target != null and _cooldowns.has(target.get_instance_id())


## Where the patch points now (world space, unit).
func world_direction() -> Vector3:
	return (raft.global_basis.orthonormalized() * local_direction).normalized()


## The spike tips' reach from the ball's centre.
func reach() -> float:
	return raft.radius + SPIKE_LENGTH


## The velocity of the patch's tips through the world.
func tip_velocity() -> Vector3:
	return raft.velocity + raft.spin.cross(world_direction() * reach())


## One tick (public so tests can step it): cool down, then sweep into balls and fighters.
func check(delta: float) -> void:
	if raft == null:
		return
	for key in _cooldowns.keys():
		_cooldowns[key] = float(_cooldowns[key]) - delta
		if float(_cooldowns[key]) <= 0.0:
			_cooldowns.erase(key)
	var direction := world_direction()
	var tips := raft.center() + direction * (raft.radius + SPIKE_LENGTH * 0.7)
	var velocity := tip_velocity()
	for node in get_tree().get_nodes_in_group(RaftFrame.GROUP):
		var other := node as RaftFrame
		if other != null and other != raft:
			_try_raft(other, tips, velocity)
	var patch_width := raft.radius * sin(PATCH_ANGLE)
	for node in get_tree().get_nodes_in_group(RaftWalker.WALKERS_GROUP):
		var walker := node as RaftWalker
		if walker != null and walker.is_in_bout():
			_try_walker(walker, tips, velocity, patch_width)


func _try_raft(other: RaftFrame, tips: Vector3, velocity: Vector3) -> void:
	var key := other.get_instance_id()
	if _cooldowns.has(key):
		return
	var into := other.center() - tips
	if into.length() > other.radius:
		return
	var normal := into.normalized()
	var closing := (velocity - other.velocity).dot(normal)
	if closing < HIT_SPEED:
		return
	_cooldowns[key] = COOLDOWN_SECONDS
	var point := other.center() - normal * other.radius
	var impulse := closing * SECTION_MASS
	other.push(Vector3(normal.x, 0.0, normal.z) * closing * SECTION_MASS / other.mass())
	other.take_blow(impulse, point)
	var links := other.get_node_or_null(^"Links") as RaftLinks
	if links != null:
		links.strike(point, 0.5, maxi(1, ceili(impulse * LINKS_PER_IMPULSE)), normal * closing)
	EventBus.emit(ArmedSectionHit.new(raft, other, point, closing))


func _try_walker(walker: RaftWalker, tips: Vector3, velocity: Vector3, patch_width: float) -> void:
	var key := walker.get_instance_id()
	if _cooldowns.has(key):
		return
	var body := walker.global_position + walker.up() * 0.5
	if body.distance_to(tips) > patch_width + walker.body_radius() + SPIKE_LENGTH * 0.5:
		return
	var walker_velocity := walker.velocity
	if not walker.airborne and walker.raft != null:
		walker_velocity += walker.raft.velocity
	var relative := velocity - walker_velocity
	var speed := relative.length()
	if speed < HIT_SPEED:
		return
	_cooldowns[key] = COOLDOWN_SECONDS
	walker.take_hit(relative / speed * speed * FIGHTER_SHOVE / walker.mass(), body)
	EventBus.emit(ArmedSectionHit.new(raft, walker, body, speed))


func _build_spikes() -> void:
	if raft == null:
		return
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = 0.09
	mesh.height = SPIKE_LENGTH + 0.1
	mesh.radial_segments = 8
	mesh.rings = 1
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.2, 0.19, 0.18)
	iron.metallic = 0.8
	iron.roughness = 0.45
	var built_radius := raft.radius
	var side := local_direction.cross(Vector3.UP if absf(local_direction.y) < 0.9 else Vector3.RIGHT).normalized()
	for index in SPIKE_COUNT:
		var direction := local_direction
		if index > 0:
			var ring_angle := TAU * float(index - 1) / float(SPIKE_COUNT - 1)
			direction = local_direction.rotated(side.rotated(local_direction, ring_angle), PATCH_ANGLE * 0.75)
		var spike := MeshInstance3D.new()
		spike.name = "Spike%d" % index
		spike.mesh = mesh
		spike.material_override = iron
		var across := direction.cross(Vector3.UP if absf(direction.y) < 0.9 else Vector3.RIGHT).normalized()
		spike.transform = Transform3D(Basis(across, direction, across.cross(direction)), direction * (built_radius + mesh.height * 0.5 - 0.08))
		add_child(spike)
