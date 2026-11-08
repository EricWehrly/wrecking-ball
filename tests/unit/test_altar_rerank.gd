extends GutTest
## Re-rank arithmetic on a 15-entry chain: barrel_0 .. barrel_14 at ranks 1..15.

var catalog: GunCatalog
var prefs: ComponentPreferences
var slot: int = 1


func before_each() -> void:
	catalog = AltarFixtures.wide_catalog(15, 1)
	prefs = ComponentPreferences.new(catalog.body(&"body_0"), catalog)
	for n in 15:
		prefs.insert(slot, StringName("barrel_%d" % n))


func _rank(n: int) -> int:
	return prefs.position_of(slot, StringName("barrel_%d" % n))


func test_chain_starts_in_insertion_order() -> void:
	assert_eq(_rank(0), 1)
	assert_eq(_rank(14), 15)


func test_promote_by_one() -> void:
	assert_eq(prefs.promote(slot, &"barrel_5", 1), 5)
	assert_eq(_rank(4), 6, "the displaced entry slides down one")


func test_demote_by_one() -> void:
	assert_eq(prefs.promote(slot, &"barrel_5", -1), 7)
	assert_eq(_rank(6), 6)


func test_promote_by_ten() -> void:
	assert_eq(prefs.promote(slot, &"barrel_12", 10), 3)


func test_promote_clamps_at_rank_one() -> void:
	assert_eq(prefs.promote(slot, &"barrel_3", 100), 1)
	assert_eq(_rank(0), 2)


func test_demote_clamps_at_last_rank() -> void:
	assert_eq(prefs.promote(slot, &"barrel_3", -100), 15)
	assert_eq(prefs.chain(slot).size(), 15)


func test_set_position_moves_to_exact_rank() -> void:
	assert_eq(prefs.set_position(slot, &"barrel_14", 13), 13)
	assert_eq(_rank(12), 14)
	assert_eq(_rank(13), 15)


func test_set_position_clamps_both_ends() -> void:
	assert_eq(prefs.set_position(slot, &"barrel_7", 99), 15)
	assert_eq(prefs.set_position(slot, &"barrel_7", 0), 1)
	assert_eq(prefs.set_position(slot, &"barrel_7", -5), 1)


func test_set_position_inserts_a_new_entry() -> void:
	var fresh := ComponentPreferences.new(catalog.body(&"body_0"), catalog)
	assert_eq(fresh.set_position(slot, &"barrel_2", 4), 1, "past the end of an empty chain lands at the end")
	fresh.insert(slot, &"barrel_1")
	assert_eq(fresh.set_position(slot, &"barrel_3", 2), 2)


func test_insert_at_position_shifts_followers() -> void:
	var fresh := ComponentPreferences.new(catalog.body(&"body_0"), catalog)
	fresh.insert(slot, &"barrel_0")
	fresh.insert(slot, &"barrel_1")
	assert_eq(fresh.insert(slot, &"barrel_2", 2), 2)
	assert_eq(fresh.chain(slot), [&"barrel_0", &"barrel_2", &"barrel_1"])


func test_insert_of_existing_entry_moves_rather_than_duplicates() -> void:
	prefs.insert(slot, &"barrel_9", 1)
	assert_eq(prefs.chain(slot).size(), 15)
	assert_eq(_rank(9), 1)


func test_remove_closes_the_gap() -> void:
	assert_true(prefs.remove(slot, &"barrel_0"))
	assert_eq(_rank(1), 1)
	assert_false(prefs.remove(slot, &"barrel_0"))


func test_moving_an_absent_entry_is_a_no_op() -> void:
	assert_eq(prefs.promote(slot, &"barrel_short", 1), 0)
	assert_eq(prefs.chain(slot).size(), 15)


func test_unrelated_chains_are_untouched_by_a_rerank() -> void:
	prefs.insert(0, &"stock_0")
	prefs.promote(slot, &"barrel_9", 5)
	assert_eq(prefs.chain(0), [&"stock_0"])
