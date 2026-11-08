class_name DimensionCatalog
extends RefCounted
## The static dimension and lock definitions a DimensionState plays against.

const BASE_ID := &"base"

var dimensions: Dictionary = {}
var locks: Dictionary = {}
var lock_order: Array[StringName] = []


func add_dimension(dimension: DimensionDef) -> void:
	dimensions[dimension.id] = dimension


func add_lock(lock: LockDef) -> void:
	if not locks.has(lock.id):
		lock_order.append(lock.id)
	locks[lock.id] = lock


func get_dimension(dimension_id: StringName) -> DimensionDef:
	return dimensions.get(dimension_id)


func get_lock(lock_id: StringName) -> LockDef:
	return locks.get(lock_id)


func root_of(dimension_id: StringName) -> StringName:
	var dimension := get_dimension(dimension_id)
	return dimension.root_id() if dimension else dimension_id


func locks_for_root(root_id: StringName) -> Array[LockDef]:
	var result: Array[LockDef] = []
	for lock_id: StringName in lock_order:
		var lock: LockDef = locks[lock_id]
		if lock.dimension_id == root_id:
			result.append(lock)
	return result


func variants_of(root_id: StringName) -> Array[DimensionDef]:
	var result: Array[DimensionDef] = []
	for dimension: DimensionDef in dimensions.values():
		if dimension.is_variant() and dimension.variant_of == root_id:
			result.append(dimension)
	return result


## Authoring problems; empty when the catalog is consistent.
func validate() -> Array[String]:
	var problems: Array[String] = []
	if not dimensions.has(BASE_ID):
		problems.append("missing base dimension '%s'" % BASE_ID)
	for lock_id: StringName in lock_order:
		var lock: LockDef = locks[lock_id]
		if not dimensions.has(lock.dimension_id):
			problems.append("lock '%s' targets unknown dimension '%s'" % [lock.id, lock.dimension_id])
	for dimension: DimensionDef in dimensions.values():
		if dimension.is_variant():
			var root := get_dimension(dimension.variant_of)
			if root == null:
				problems.append("variant '%s' has unknown root '%s'" % [dimension.id, dimension.variant_of])
			elif root.complexity_cost != dimension.complexity_cost:
				problems.append("variant '%s' cost differs from root '%s'" % [dimension.id, root.id])
	return problems


## Greybox placeholders after Dimensions-Catalog.md. Ability and boss assignments beyond the
## America dimension are invented; only names and ids are meant to survive.
static func build_default() -> DimensionCatalog:
	var catalog := DimensionCatalog.new()

	catalog.add_dimension(_dimension(BASE_ID, "Regular Plane", 0, [], [], [], []))
	catalog.add_dimension(_dimension(&"america_high_school", "America / High School", 1,
		[DimensionDef.ABILITY_DASH], [&"suppression_fire"],
		[&"pursuers", &"chargers"], [&"school_halls"]))
	catalog.add_dimension(_dimension(&"demon", "Demon", 2,
		[DimensionDef.ABILITY_SLAM], [&"damage_over_time"],
		[&"skeletons", &"vampires", &"devils"], [&"castle"]))
	catalog.add_dimension(_dimension(&"wizard", "Wizard", 2,
		[DimensionDef.ABILITY_JUMP], [&"slow", &"stun"],
		[&"apprentices", &"casters"], [&"castle"]))
	catalog.add_dimension(_dimension(&"medieval", "Medieval", 2,
		[], [&"piercing"], [&"footmen", &"cavalry"], [&"castle"]))
	catalog.add_dimension(_dimension(&"sci_fi", "Sci-Fi", 3,
		[], [&"chain_attacks"], [&"drones", &"turrets"], [&"spaceship"]))
	catalog.add_dimension(_dimension(&"dystopian", "Dystopian", 3,
		[], [&"area_of_effect"], [&"enforcers", &"hunters"], [&"city"]))
	catalog.add_dimension(_dimension(&"voodoo_swamp", "Voodoo / Swamp", 3,
		[], [&"friendly_fire_curse"], [&"zombies", &"loa"], [&"swamp"]))
	catalog.add_dimension(_dimension(&"norman_rockwell", "Norman Rockwell", 1,
		[], [], [], [&"midcentury_town"]))

	var haunted := _dimension(&"america_haunted", "America / High School (Haunted)", 1,
		[DimensionDef.ABILITY_DASH], [&"suppression_fire"],
		[&"pursuers", &"chargers", &"ghosts"], [&"school_halls"])
	haunted.variant_of = &"america_high_school"
	haunted.variant_requirement = LockDef.world_condition(&"haunted_req", &"america_high_school", _ids([&"spooky_moon"]))
	catalog.add_dimension(haunted)
	var flooded := _dimension(&"demon_flooded", "Demon (Flooded)", 2,
		[DimensionDef.ABILITY_SLAM], [&"damage_over_time"],
		[&"skeletons", &"vampires", &"devils"], [&"flooded_castle"])
	flooded.variant_of = &"demon"
	flooded.variant_requirement = LockDef.world_condition(&"flooded_req", &"demon", _ids([&"dam_broken"]))
	catalog.add_dimension(flooded)

	var super_cop := &"super_cop"
	var blue_devil := &"blue_devil"
	var pirate := &"pirate_skeleton"
	var hunter := &"dystopian_hunter"
	var baron := &"baron_samedi"

	catalog.add_lock(LockDef.kill_bosses(&"ahs_single", &"america_high_school", 1))
	catalog.add_lock(LockDef.composite(&"ahs_timed", &"america_high_school", _locks([
		LockDef.kill_bosses(&"", &"", 1),
		LockDef.world_condition(&"", &"", _ids([&"under_time_limit"])),
	])))
	catalog.add_lock(LockDef.kill_bosses(&"demon_single", &"demon", 1))
	catalog.add_lock(LockDef.kill_bosses(&"demon_double", &"demon", 2))
	catalog.add_lock(LockDef.kill_bosses(&"wizard_single", &"wizard", 1))
	catalog.add_lock(LockDef.world_condition(&"wizard_torch", &"wizard", _ids([&"torch_lit"])))
	catalog.add_lock(LockDef.kill_bosses(&"medieval_double", &"medieval", 2))
	catalog.add_lock(LockDef.boss_combination(&"medieval_pair", &"medieval", _ids([blue_devil, pirate])))
	catalog.add_lock(LockDef.kill_bosses(&"scifi_triple", &"sci_fi", 3))
	catalog.add_lock(LockDef.composite(&"scifi_power", &"sci_fi", _locks([
		LockDef.kill_bosses(&"", &"", 1),
		LockDef.world_condition(&"", &"", _ids([&"power_restored"])),
	])))
	catalog.add_lock(LockDef.boss_combination(&"dystopian_pair", &"dystopian", _ids([super_cop, hunter])))
	catalog.add_lock(LockDef.kill_bosses(&"dystopian_triple", &"dystopian", 3))
	catalog.add_lock(LockDef.boss_combination(&"voodoo_trio", &"voodoo_swamp", _ids([blue_devil, pirate, baron])))
	catalog.add_lock(LockDef.composite(&"voodoo_quest", &"voodoo_swamp", _locks([
		LockDef.kill_bosses(&"", &"", 2),
		LockDef.world_condition(&"", &"", _ids([&"lake_frozen", &"torch_lit"])),
	])))
	catalog.add_lock(LockDef.world_condition(&"rockwell_garden", &"norman_rockwell", _ids([&"garden_tended"])))
	catalog.add_lock(LockDef.world_condition(&"rockwell_torch", &"norman_rockwell", _ids([&"torch_lit"])))
	return catalog


static func _dimension(p_id: StringName, p_name: String, cost: int, abilities: Array, mechanics: Array,
		enemies: Array, terrain: Array) -> DimensionDef:
	var dimension := DimensionDef.new()
	dimension.id = p_id
	dimension.display_name = p_name
	dimension.complexity_cost = cost
	dimension.ability_unlocks = _ids(abilities)
	dimension.mechanic_unlocks = _ids(mechanics)
	dimension.enemy_set_ids = _ids(enemies)
	dimension.terrain_set_ids = _ids(terrain)
	return dimension


static func _ids(values: Array) -> Array[StringName]:
	var result: Array[StringName] = []
	result.assign(values)
	return result


static func _locks(values: Array) -> Array[LockDef]:
	var result: Array[LockDef] = []
	result.assign(values)
	return result
