extends RefCounted
## Capture setup (screenshot.sh via CAPTURE_SETUP_SCRIPT) for scenes/dev/first_fight.tscn: a close three-quarter view of
## the ball with a mixed loadout and one still chaser and shooter beside it. Env: SHOWCASE_GUNS total guns (default 30),
## SHOWCASE_WEAR=0..1 weakens every bond by that fraction, SHOWCASE_DISTANCE camera distance in metres (default 2.6).

const LOADOUT: Array[String] = [
	"res://resources/combat/gun_pistol.tres",
	"res://resources/combat/gun_pistol.tres",
	"res://resources/combat/gun_rifle.tres",
	"res://resources/combat/gun_pistol.tres",
	"res://resources/combat/gun_rifle.tres",
	"res://resources/combat/gun_cannon.tres",
]
const CHASER := "res://resources/combat/enemy_chaser.tres"
const SHOOTER := "res://resources/combat/enemy_shooter.tres"


func setup(scene: Node) -> Variant:
	if not scene.is_node_ready():
		return false
	var ball := scene.get_node("Ball") as Ball
	var rig := ball.get_node("GunRig") as GunRig
	var combat := ball.get_node("CombatController") as CombatController
	ball.freeze = true
	combat.enabled = false
	var specs: Array[GunSpec] = []
	for path in LOADOUT:
		specs.append(load(path))
	var target_guns := int(OS.get_environment("SHOWCASE_GUNS")) if OS.has_environment("SHOWCASE_GUNS") else 30
	GunLoadout.add_guns(ball, rig, target_guns - rig.attached_count(), specs)
	_wear_bonds(combat)
	_place_enemy(scene, ball, CHASER, Vector3(-1.7, 0.0, -0.4))
	_place_enemy(scene, ball, SHOOTER, Vector3(1.9, 0.0, -0.9))
	return _camera(scene, ball)


func _wear_bonds(combat: CombatController) -> void:
	var wear := float(OS.get_environment("SHOWCASE_WEAR")) if OS.has_environment("SHOWCASE_WEAR") else 0.0
	if wear <= 0.0:
		return
	for gun in combat._rig.attached_guns():
		combat.bonds.weaken(gun, combat.bonds.strength_of(gun) * wear)
		combat._presentation_of(gun).show_bond_ratio(combat.bonds.ratio_of(gun))


func _place_enemy(scene: Node, ball: Ball, def_path: String, offset: Vector3) -> void:
	var def := (load(def_path) as EnemyDef).duplicate() as EnemyDef
	def.move_speed = 0.0
	def.attack_interval = 100000.0
	var enemy := Enemy.create(def, ball)
	scene.add_child(enemy)
	enemy.global_position = Vector3(ball.global_position.x + offset.x, def.hit_radius, ball.global_position.z + offset.z)


func _camera(scene: Node, ball: Ball) -> Camera3D:
	var distance := float(OS.get_environment("SHOWCASE_DISTANCE")) if OS.has_environment("SHOWCASE_DISTANCE") else 2.6
	var camera := Camera3D.new()
	camera.fov = 55.0
	scene.add_child(camera)
	camera.global_position = ball.global_position + Vector3(0.35, 0.45, 1.0).normalized() * distance
	camera.look_at(ball.global_position + Vector3(0.0, -0.1, 0.0))
	return camera
