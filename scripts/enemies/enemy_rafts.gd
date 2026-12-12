class_name EnemyRafts
extends RefCounted
## Builds a ring of enemies, each on its own chain raft, around the hero's raft.

const GAP := 3.5
const FIRST_ANGLE_DEGREES := 0.0


## One enemy per archetype id around `hero_raft`, `gap` metres of water off her ball. A full circle
## (`spread_degrees` 360) spaces them evenly, the first straight ahead (-Z); a smaller spread
## stands them in an arc of that width centred straight ahead.
## `armed`: their balls carry a spiked section (the difficulty decides; the sandbox has a flag).
static func spawn_ring(parent: Node3D, hero_raft: RaftFrame, hero: RaftWalker, rig: WreckingRig, ids: Array[StringName], armed: bool = false, gap: float = GAP, spread_degrees: float = 360.0) -> Array[RaftEnemy]:
	var archetypes: Array[EnemyArchetype] = []
	for id in ids:
		var archetype := EnemyArchetypes.by_id(id)
		if archetype == null:
			push_warning("EnemyRafts: no archetype '%s'" % id)
			continue
		archetypes.append(archetype)
	return spawn_ring_of(parent, hero_raft, hero, rig, archetypes, armed, gap, spread_degrees)


## `spawn_ring` for archetypes already built (the sandbox's enlarged practice sets, say).
static func spawn_ring_of(parent: Node3D, hero_raft: RaftFrame, hero: RaftWalker, rig: WreckingRig, archetypes: Array[EnemyArchetype], armed: bool = false, gap: float = GAP, spread_degrees: float = 360.0) -> Array[RaftEnemy]:
	var enemies: Array[RaftEnemy] = []
	var count := archetypes.size()
	for index in count:
		var archetype := archetypes[index]
		var angle := deg_to_rad(FIRST_ANGLE_DEGREES) + TAU * float(index) / float(count)
		if spread_degrees < 360.0:
			angle = deg_to_rad(spread_degrees) * (float(index) - float(count - 1) * 0.5) / maxf(float(count - 1), 1.0)
		var direction := Vector3.FORWARD.rotated(Vector3.UP, angle)
		var center := hero_raft.center() + direction * (hero_raft.radius + gap + archetype.raft_radius())
		enemies.append(spawn(parent, archetype, center, hero, rig, index + 1, armed))
	return enemies


static func spawn(parent: Node3D, archetype: EnemyArchetype, center: Vector3, hero: RaftWalker, rig: WreckingRig, seed_value: int, armed: bool = false) -> RaftEnemy:
	var raft := RaftFrame.new()
	raft.name = "%sRaft" % archetype.display_name.to_pascal_case()
	raft.radius = archetype.raft_radius()
	raft.density = archetype.raft_density
	parent.add_child(raft)
	raft.float_at(center)
	var links := RaftLinks.new()
	links.name = "Links"
	raft.add_child(links)
	links.build(archetype.raft_radius())
	if armed:
		var around := Vector3.RIGHT.rotated(Vector3.UP, TAU * fmod(float(seed_value) * 0.618, 1.0))
		ArmedSection.arm(raft, around)
	if rig != null:
		var strikes := RaftStrikes.new()
		strikes.name = "RaftStrikes"
		parent.add_child(strikes)
		strikes.watch(rig, raft, links)
	var enemy := RaftEnemy.new()
	enemy.setup(archetype, raft, hero, seed_value)
	enemy.name = archetype.display_name.to_pascal_case()
	parent.add_child(enemy)
	var toward_hero := (hero.global_position - raft.center())
	enemy.place_on(raft, Vector3.UP, toward_hero)
	return enemy
