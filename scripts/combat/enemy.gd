class_name Enemy
extends Node3D
## A greybox enemy: no physics body, a hit sphere the controller tests analytically, a few lines of steering.
## It reaches the fight only through events (`BallStruck`, `EnemyProjectileFired`, `EnemyDied`).

const GROUP := &"enemies"
const MIN_MESH_SCALE := 0.6
const REACH_EPSILON := 0.05

@export var def: EnemyDef

var target: Node3D
var health: float = 0.0
var dead: bool = false
var velocity: Vector3 = Vector3.ZERO

var _attack_cooldown: float = 0.0
var _mesh: MeshInstance3D
var _body_height: float = 0.0
var _target_rig: GunRig


static func create(p_def: EnemyDef, p_target: Node3D) -> Enemy:
	var enemy := Enemy.new()
	enemy.def = p_def
	enemy.target = p_target
	return enemy


func _ready() -> void:
	if def == null:
		def = EnemyDef.new()
	health = def.max_health
	_attack_cooldown = def.attack_interval
	add_to_group(GROUP)
	if get_child_count() == 0:
		_add_greybox_mesh()


func _physics_process(delta: float) -> void:
	advance(delta)


func hit_center() -> Vector3:
	return global_position


func health_ratio() -> float:
	return clampf(health / def.max_health, 0.0, 1.0)


## Returns true if this hit killed it.
func take_damage(amount: float) -> bool:
	if dead:
		return false
	health -= amount
	if health > 0.0:
		_refresh_mesh_scale()
		return false
	dead = true
	health = 0.0
	remove_from_group(GROUP)
	EventBus.emit(EnemyDied.new(self, def, global_position))
	queue_free()
	return true


func advance(delta: float) -> void:
	if dead or target == null or not is_instance_valid(target):
		return
	_attack_cooldown = maxf(_attack_cooldown - delta, 0.0)
	var flat_offset := target.global_position - global_position
	flat_offset.y = 0.0
	var gap := flat_offset.length()
	var direction := flat_offset / gap if gap > 0.001 else Vector3.ZERO
	velocity = _desired_velocity(direction, gap)
	global_position += velocity * delta
	if _attack_cooldown <= 0.0 and _can_attack(gap):
		_attack_cooldown = def.attack_interval
		_attack()


func target_radius() -> float:
	if _target_rig == null:
		_target_rig = target.get_node_or_null("GunRig") as GunRig
	return _target_rig.outer_radius() if _target_rig != null else 0.5


func _melee_reach() -> float:
	return target_radius() + def.attack_range


func _desired_velocity(direction: Vector3, gap: float) -> Vector3:
	if def.kind == EnemyDef.Kind.CHASER:
		return direction * def.move_speed if gap > _melee_reach() else Vector3.ZERO
	if gap > def.preferred_range:
		return direction * def.move_speed
	if gap < def.preferred_range * 0.6:
		return -direction * def.move_speed
	return Vector3.ZERO


func _can_attack(gap: float) -> bool:
	if def.kind == EnemyDef.Kind.CHASER:
		return gap <= _melee_reach() + REACH_EPSILON
	return gap <= def.attack_range


func _attack() -> void:
	var ball := target as RigidBody3D
	if def.kind == EnemyDef.Kind.CHASER:
		EventBus.emit(BallStruck.new(ball, global_position, def.attack_damage))
		return
	var origin := global_position
	var distance := origin.distance_to(target.global_position)
	var flight_time := maxf(distance / def.projectile_speed, 0.1)
	var destination := target.global_position
	if ball != null:
		destination += ball.linear_velocity * flight_time
	EventBus.emit(EnemyProjectileFired.new(
		ball, origin, destination, flight_time, Vector3(0.0, -def.arc_gravity, 0.0), def.attack_damage,
	))


func _add_greybox_mesh() -> void:
	var capsule := CapsuleMesh.new()
	capsule.radius = def.hit_radius * def.body_radius_scale
	capsule.height = maxf(def.hit_radius * def.body_height_scale, capsule.radius * 2.0)
	_body_height = capsule.height
	_mesh = MeshInstance3D.new()
	_mesh.mesh = capsule
	var material := StandardMaterial3D.new()
	material.albedo_color = def.color
	_mesh.material_override = material
	add_child(_mesh)
	_refresh_mesh_scale()


func _refresh_mesh_scale() -> void:
	if _mesh == null:
		return
	var shrink := lerpf(MIN_MESH_SCALE, 1.0, health_ratio())
	_mesh.scale = Vector3.ONE * shrink
	_mesh.position.y = -def.hit_radius + _body_height * shrink * 0.5
