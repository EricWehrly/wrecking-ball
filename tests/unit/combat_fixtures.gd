class_name CombatFixtures
extends RefCounted
## Test helpers for the combat tests: a frozen ball with a rig and a controller whose clock the test drives by hand,
## guns placed by direction, and enemies that stand still and never attack unless a test says so.

const COMBAT_BALL := "res://scenes/combat/combat_ball.tscn"
const PISTOL := "res://resources/combat/gun_pistol.tres"
const RIFLE := "res://resources/combat/gun_rifle.tres"
const CANNON := "res://resources/combat/gun_cannon.tres"
const CHASER := "res://resources/combat/enemy_chaser.tres"
const SHOOTER := "res://resources/combat/enemy_shooter.tres"


class Arena extends RefCounted:
	var world: Node3D
	var ball: Ball
	var rig: GunRig
	var combat: CombatController


static func arena(test: GutTest) -> Arena:
	var made := Arena.new()
	made.world = Node3D.new()
	test.add_child_autofree(made.world)
	made.ball = load(COMBAT_BALL).instantiate()
	made.ball.freeze = true
	made.world.add_child(made.ball)
	made.rig = made.ball.get_node("GunRig")
	made.combat = made.ball.get_node("CombatController")
	made.combat.enabled = false
	return made


static func spec(path: String) -> CombatGunSpec:
	return (load(path) as CombatGunSpec).duplicate()


static func spec_list(path: String) -> Array[GunSpec]:
	var list: Array[GunSpec] = [spec(path)]
	return list


## Frees an arena built mid-test so its enemies leave the shared enemy group at once.
static func dispose(made: Arena) -> void:
	made.world.free()


## Attaches a gun to the free socket nearest `local_direction` (in the ball's own frame).
static func gun_facing(made: Arena, local_direction: Vector3, gun_spec: GunSpec = null) -> Gun:
	var lattice := GunSocketLattice.for_capacity(GunRig.SOCKET_CAPACITY)
	var socket_index := lattice.nearest(local_direction.normalized(), _is_free.bind(made.rig))
	var gun := Gun.new()
	gun.spec = gun_spec if gun_spec != null else spec(PISTOL)
	made.world.add_child(gun)
	assert(made.rig.attach_now(gun, socket_index, true), "socket %d should take a gun" % socket_index)
	return gun


static func _is_free(socket_index: int, rig: GunRig) -> bool:
	return rig.socket_occupant(socket_index) == null


static func still_def(health: float = 20.0, threat: float = 1.0) -> EnemyDef:
	var def := EnemyDef.new()
	def.max_health = health
	def.move_speed = 0.0
	def.attack_interval = 100000.0
	def.threat = threat
	return def


static func enemy_at(made: Arena, position: Vector3, def: EnemyDef = null) -> Enemy:
	var enemy := Enemy.create(def if def != null else still_def(), made.ball)
	made.world.add_child(enemy)
	enemy.global_position = position
	return enemy


## Runs the controller through `count` whole clock ticks.
static func run_ticks(made: Arena, count: int) -> void:
	for _tick in count:
		made.combat.advance(made.combat.clock.tick_seconds())
