class_name EnemyArchetypes
extends RefCounted
## The five arena fighters. Stand-in models until the shieldman and spearman are generated.

const MODELS := "res://assets/characters/arena/"

static func all() -> Array[EnemyArchetype]:
	return [shieldman(), spearman(), thug(), netter(), brute(), scissor(), laquearius(), basher(), veles(), poleman(), boxer()]


static func by_id(id: StringName) -> EnemyArchetype:
	for archetype in all():
		if archetype.id == id:
			return archetype
	return null


static func _model(name: String, fallback: String) -> String:
	var path := MODELS + name + ".glb"
	return path if ResourceLoader.exists(path) else MODELS + fallback + ".glb"


static func shieldman() -> EnemyArchetype:
	var a := EnemyArchetype.new()
	a.id = &"shieldman"
	a.patience = 1.4
	a.feint_chance = 0.3
	a.reset_seconds = 1.0
	a.circling = 0.5
	a.boards = true
	a.accuracy = 0.85
	a.aptitude = 0.7
	a.hold_up = 0.68
	a.poise = 3.0
	a.defence_skill = 0.1
	a.display_name = "Shieldman"
	a.model_path = _model("shieldman", "thug")
	a.weapon = EnemyArchetype.Weapon.SWORD_AND_SHIELD
	a.mass = 1.1
	a.walk_speed = 2.8
	a.reach = 2.2
	a.windup_seconds = 0.45
	a.recover_seconds = 0.6
	a.shove = 5.0
	a.engage_gap = 0.4
	a.raft_speed = 1.6
	a.block_arc_degrees = 110.0
	return a


static func spearman() -> EnemyArchetype:
	var a := EnemyArchetype.new()
	a.id = &"spearman"
	a.patience = 2.2
	a.feint_chance = 0.15
	a.reset_seconds = 1.2
	a.circling = 0.4
	a.weak_inside_guard = true
	a.accuracy = 0.8
	a.aptitude = 0.6
	a.hold_up = 0.7
	a.poise = 2.0
	a.defence_skill = 0.2
	a.display_name = "Spearman"
	a.model_path = _model("spearman", "netter")
	a.weapon = EnemyArchetype.Weapon.SPEAR
	a.mass = 1.0
	a.walk_speed = 2.6
	a.reach = 3.3
	a.windup_seconds = 0.6
	a.recover_seconds = 0.8
	a.shove = 6.0
	a.shove_lift = 0.1
	a.weapon_mass = 2.0
	a.engage_gap = 1.3
	a.raft_speed = 1.2
	return a


static func thug() -> EnemyArchetype:
	var a := EnemyArchetype.new()
	a.id = &"thug"
	a.patience = 0.6
	a.feint_chance = 0.4
	a.reset_seconds = 0.6
	a.circling = 0.6
	a.boards = true
	a.accuracy = 0.8
	a.aptitude = 0.85
	a.hold_up = 0.65
	a.poise = 1.5
	a.defence_skill = 0.3
	a.display_name = "Axe thug"
	a.model_path = _model("thug", "thug")
	a.weapon = EnemyArchetype.Weapon.HAND_AXES
	a.mass = 0.85
	a.walk_speed = 4.2
	a.reach = 1.7
	a.windup_seconds = 0.25
	a.recover_seconds = 0.35
	a.shove = 3.5
	a.weapon_mass = 1.5
	a.engage_gap = 0.3
	a.raft_speed = 2.6
	a.raft_density = 0.5
	return a


static func netter() -> EnemyArchetype:
	var a := EnemyArchetype.new()
	a.id = &"netter"
	a.patience = 1.8
	a.feint_chance = 0.2
	a.reset_seconds = 1.0
	a.circling = 0.45
	a.weak_inside_guard = true
	a.accuracy = 0.8
	a.aptitude = 0.75
	a.hold_up = 0.68
	a.poise = 2.0
	a.defence_skill = 0.2
	a.display_name = "Netter"
	a.model_path = _model("netter", "netter")
	a.weapon = EnemyArchetype.Weapon.NET_AND_TRIDENT
	a.mass = 0.9
	a.walk_speed = 3.4
	a.reach = 2.4
	a.windup_seconds = 0.5
	a.recover_seconds = 0.6
	a.shove = 4.5
	a.weapon_mass = 2.0
	a.engage_gap = 3.0
	a.raft_speed = 1.4
	a.net_range = 9.0
	return a


## Catches the hero's chain in the crescent blade on his left forearm and dares her to yank him
## off his ball; up close, a short fast cut. He doesn't board: he waits for the swing.
static func scissor() -> EnemyArchetype:
	var a := EnemyArchetype.new()
	a.id = &"scissor"
	a.accuracy = 0.85
	a.aptitude = 0.7
	a.hold_up = 0.68
	a.poise = 3.0
	a.defence_skill = 0.0
	a.display_name = "Scissor"
	a.model_path = _model("scissor", "thug")
	a.weapon = EnemyArchetype.Weapon.SCISSOR
	a.mass = 1.15
	a.walk_speed = 3.0
	a.reach = 1.8
	a.windup_seconds = 0.3
	a.recover_seconds = 0.45
	a.shove = 4.0
	a.weapon_mass = 1.5
	a.engage_gap = 0.5
	a.raft_speed = 1.8
	a.catch_skill = 0.6
	return a


## Throws a lasso from range and hauls his catch toward him, off her footing; close in, a dagger.
static func laquearius() -> EnemyArchetype:
	var a := EnemyArchetype.new()
	a.id = &"laquearius"
	a.accuracy = 0.8
	a.aptitude = 0.75
	a.hold_up = 0.7
	a.poise = 2.0
	a.defence_skill = 0.25
	a.display_name = "Laquearius"
	a.model_path = _model("laquearius", "netter")
	a.weapon = EnemyArchetype.Weapon.LASSO
	a.mass = 0.95
	a.walk_speed = 3.4
	a.reach = 1.5
	a.windup_seconds = 0.25
	a.recover_seconds = 0.4
	a.shove = 3.0
	a.weapon_mass = 0.8
	a.engage_gap = 2.6
	a.raft_speed = 1.6
	a.lasso_range = 8.0
	return a


## No blade: a big shield he bashes with, lunging in. His blows only shove (pure sumo), and
## braced behind the shield he's a wall: a shove from in front barely moves him.
static func basher() -> EnemyArchetype:
	var a := EnemyArchetype.new()
	a.id = &"basher"
	a.boards = true
	a.accuracy = 0.85
	a.aptitude = 0.6
	a.hold_up = 0.7
	a.poise = 5.0
	a.defence_skill = 0.0
	a.display_name = "Shield-basher"
	a.model_path = _model("basher", "brute")
	a.weapon = EnemyArchetype.Weapon.BASH_SHIELD
	a.mass = 1.6
	a.walk_speed = 2.6
	a.reach = 1.6
	a.windup_seconds = 0.5
	a.recover_seconds = 0.7
	a.shove = 9.0
	a.shove_lift = 0.15
	a.weapon_mass = 4.0
	a.engage_gap = 0.3
	a.raft_speed = 1.5
	a.wounds = false
	a.bash_lunge = 3.0
	a.frontal_brace = 0.35
	return a


## A skirmisher: lobs javelins across the water, mostly at his opponent's ball (chipping it and
## shaking her), and keeps his distance; close in he only has a jab.
static func veles() -> EnemyArchetype:
	var a := EnemyArchetype.new()
	a.id = &"veles"
	a.accuracy = 0.75
	a.aptitude = 0.8
	a.hold_up = 0.7
	a.poise = 1.5
	a.defence_skill = 0.3
	a.display_name = "Veles"
	a.model_path = _model("veles", "thug")
	a.weapon = EnemyArchetype.Weapon.JAVELINS
	a.mass = 0.8
	a.walk_speed = 3.8
	a.reach = 1.5
	a.windup_seconds = 0.3
	a.recover_seconds = 0.5
	a.shove = 2.5
	a.weapon_mass = 1.0
	a.engage_gap = 4.0
	a.raft_speed = 2.0
	a.javelin_range = 13.0
	return a


## Sets a long hook in his opponent's ball and holds it at the pole's length: closes are pushed off,
## retreats dragged back, and he twists the ball to roll her off it. Up close, a butt-end jab.
static func poleman() -> EnemyArchetype:
	var a := EnemyArchetype.new()
	a.id = &"poleman"
	a.accuracy = 0.8
	a.aptitude = 0.75
	a.hold_up = 0.7
	a.poise = 2.5
	a.defence_skill = 0.15
	a.display_name = "Pole-hook"
	a.model_path = _model("poleman", "netter")
	a.weapon = EnemyArchetype.Weapon.POLE_HOOK
	a.mass = 1.05
	a.walk_speed = 3.0
	a.reach = 2.1
	a.windup_seconds = 0.4
	a.recover_seconds = 0.5
	a.shove = 3.5
	a.weapon_mass = 2.0
	a.engage_gap = 1.8
	a.raft_speed = 1.6
	a.hook_reach = 3.0
	return a


## Caestus on both fists: fast, short punches that stagger more than they wound, and on the same
## ball he grabs, holds a moment, and throws you off it. He boards to get there.
static func boxer() -> EnemyArchetype:
	var a := EnemyArchetype.new()
	a.id = &"boxer"
	a.boards = true
	a.accuracy = 0.9
	a.aptitude = 0.85
	a.hold_up = 0.66
	a.poise = 2.0
	a.defence_skill = 0.3
	a.display_name = "Boxer"
	a.model_path = _model("boxer", "thug")
	a.weapon = EnemyArchetype.Weapon.CAESTUS
	a.mass = 1.0
	a.walk_speed = 4.0
	a.reach = 1.5
	a.windup_seconds = 0.15
	a.recover_seconds = 0.25
	a.shove = 5.5
	a.shove_lift = 0.05
	a.weapon_mass = 0.6
	a.engage_gap = 0.2
	a.raft_speed = 2.4
	a.grab_range = 0.9
	return a


static func brute() -> EnemyArchetype:
	var a := EnemyArchetype.new()
	a.id = &"brute"
	a.patience = 1.6
	a.feint_chance = 0.0
	a.reset_seconds = 1.6
	a.circling = 0.25
	a.accuracy = 0.75
	a.aptitude = 0.4
	a.hold_up = 0.68
	a.poise = 6.0
	a.defence_skill = 0.05
	a.display_name = "Brute"
	a.model_path = _model("brute", "brute")
	a.weapon = EnemyArchetype.Weapon.GREAT_AXE
	a.mass = 2.2
	a.walk_speed = 2.0
	a.reach = 2.6
	a.windup_seconds = 1.1
	a.recover_seconds = 1.2
	a.shove = 11.0
	a.shove_lift = 0.35
	a.weapon_mass = 9.0
	a.engage_gap = 0.1
	a.raft_speed = 1.0
	a.raft_density = 0.8
	a.body_radius = 0.45
	a.body_height = 1.95
	return a
