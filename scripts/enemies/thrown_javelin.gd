class_name ThrownJavelin
extends Node3D
## A veles's javelin: lobbed on a real arc (world gravity, it's in the air) to land at a point in
## `flight` seconds. It chips and shakes a ball it strikes (anyone's but its thrower's) and wounds
## a fighter it strikes; it's spent when it hits something or the water.

const GRAVITY := Vector3(0.0, -9.8, 0.0)
const MASS := 1.2
const LIFETIME := 3.0
const BODY_MARGIN := 0.1
## Share of its speed a struck fighter takes as a shove (before mass).
const FIGHTER_SHOVE := 0.25
const LINKS_PER_IMPULSE := 1.0 / 6.0

var thrower: RaftEnemy
var velocity := Vector3.ZERO

var _age := 0.0


## The velocity that carries a javelin from `from` to `to` in `flight` seconds.
static func lob_velocity(from: Vector3, to: Vector3, flight: float) -> Vector3:
	return (to - from - 0.5 * GRAVITY * flight * flight) / flight


func launch(p_thrower: RaftEnemy, from: Vector3, to: Vector3, flight: float) -> void:
	thrower = p_thrower
	global_position = from
	velocity = lob_velocity(from, to, flight)
	_build_visual()
	_point_along_flight()


func _physics_process(delta: float) -> void:
	tick(delta)


## One tick (public so tests can step it).
func tick(delta: float) -> void:
	if is_queued_for_deletion():
		return
	_age += delta
	velocity += GRAVITY * delta
	global_position += velocity * delta
	_point_along_flight()
	if _strike_fighter() or _strike_raft():
		queue_free()
		return
	if global_position.y < RaftFrame.WATER_LEVEL + WaterWaves.height_at_point(global_position) or _age >= LIFETIME:
		queue_free()


func _strike_fighter() -> bool:
	for node in get_tree().get_nodes_in_group(RaftWalker.WALKERS_GROUP):
		var walker := node as RaftWalker
		if walker == null or walker == thrower or not walker.is_in_bout():
			continue
		var feet := walker.global_position
		var head := feet + walker.up() * walker.body_height()
		var closest := Geometry3D.get_closest_point_to_segment(global_position, feet, head)
		if closest.distance_to(global_position) > walker.body_radius() + BODY_MARGIN:
			continue
		walker.take_hit(velocity * FIGHTER_SHOVE / walker.mass(), global_position)
		EventBus.emit(JavelinHit.new(thrower, walker, global_position))
		return true
	return false


func _strike_raft() -> bool:
	for node in get_tree().get_nodes_in_group(RaftFrame.GROUP):
		var raft := node as RaftFrame
		if raft == null or (is_instance_valid(thrower) and raft == thrower.home_raft):
			continue
		if global_position.distance_to(raft.center()) > raft.radius:
			continue
		var impulse := velocity.length() * MASS
		raft.take_blow(impulse, global_position)
		var links := raft.get_node_or_null(^"Links") as RaftLinks
		if links != null:
			links.strike(global_position, 0.3, maxi(1, ceili(impulse * LINKS_PER_IMPULSE)), velocity * 0.3)
		EventBus.emit(JavelinHit.new(thrower, raft, global_position))
		return true
	return false


func _point_along_flight() -> void:
	if velocity.length_squared() < 1e-6:
		return
	var along := velocity.normalized()
	var side := along.cross(Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT).normalized()
	global_basis = Basis(side, along, side.cross(along))


func _build_visual() -> void:
	var shaft := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.015
	mesh.bottom_radius = 0.015
	mesh.height = 1.4
	mesh.radial_segments = 6
	shaft.mesh = mesh
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.32, 0.18)
	shaft.material_override = wood
	add_child(shaft)
	var head := MeshInstance3D.new()
	var tip := CylinderMesh.new()
	tip.top_radius = 0.0
	tip.bottom_radius = 0.035
	tip.height = 0.2
	tip.radial_segments = 6
	head.mesh = tip
	head.position = Vector3(0.0, 0.8, 0.0)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.3, 0.3, 0.32)
	iron.metallic = 0.8
	head.material_override = iron
	add_child(head)
