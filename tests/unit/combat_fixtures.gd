class_name CombatFixtures
extends RefCounted
## Test helpers for the enemy and wave tests: a frozen sphere body for enemies to target, and enemies that stand still
## and never attack unless a test says so.

const CHASER := "res://resources/combat/enemy_chaser.tres"
const SHOOTER := "res://resources/combat/enemy_shooter.tres"
const TARGET_RADIUS := 0.5


class Arena extends RefCounted:
	var world: Node3D
	var ball: RigidBody3D


static func arena(test: GutTest) -> Arena:
	var made := Arena.new()
	made.world = Node3D.new()
	test.add_child_autofree(made.world)
	made.ball = RigidBody3D.new()
	made.ball.name = "Target"
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = TARGET_RADIUS
	shape.shape = sphere
	made.ball.add_child(shape)
	made.ball.freeze = true
	made.world.add_child(made.ball)
	return made


## Frees an arena built mid-test so its enemies leave the shared enemy group at once.
static func dispose(made: Arena) -> void:
	made.world.free()


static func still_def(health: float = 20.0, threat: float = 1.0) -> EnemyDef:
	var def := EnemyDef.new()
	def.max_health = health
	def.move_speed = 0.0
	def.attack_interval = 100000.0
	def.threat = threat
	return def


static func enemy_at(made: Arena, position: Vector3, def: EnemyDef = null) -> Enemy:
	var enemy := Enemy.create(def if def != null else still_def(), made.ball)
	enemy.target_radius = TARGET_RADIUS
	made.world.add_child(enemy)
	enemy.global_position = position
	return enemy
