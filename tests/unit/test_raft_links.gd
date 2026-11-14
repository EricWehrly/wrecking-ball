extends GutTest
## The wound-chain raft: layers and strands, outermost-first damage, shrink, the too-small event,
## impulse-scaled link loss and the loose chain that comes off.

var _raft: RaftFrame
var _links: RaftLinks
var _too_small_events := 0


func before_each() -> void:
	_too_small_events = 0
	EventBus.subscribe(RaftTooSmall, _on_too_small)
	_raft = RaftFrame.new()
	_raft.radius = 6.0
	_raft.position = Vector3(4.0, -3.12, -2.0)
	add_child_autofree(_raft)
	_links = RaftLinks.new()
	_raft.add_child(_links)
	_links.build(6.0)


func after_each() -> void:
	EventBus.unsubscribe(RaftTooSmall, _on_too_small)
	for child in get_tree().get_nodes_in_group(LooseChain.GROUP):
		child.free()


func _on_too_small(_event: RaftTooSmall) -> void:
	_too_small_events += 1


func _outer_point() -> Vector3:
	return _raft.position + Vector3(0.0, _links.base_radius, 0.0)


func test_link_budget_is_three_to_five_thousand() -> void:
	assert_between(_links.link_count(), 3000, 5000)


func test_core_layers_are_stud_link_and_outer_layers_are_lighter() -> void:
	assert_eq(_links.layer_count(), 5)
	for layer_index in _links.layer_count():
		assert_gt(_links.layer_total(layer_index), 100, "layer %d has chain" % layer_index)
	assert_gt(_links.layer_total(0), _links.layer_total(4), "outer layer is the biggest")


func test_a_strike_takes_outer_links_first() -> void:
	var outer_before := _links.layer_link_count(0)
	var inner_before := _links.layer_link_count(2)
	var removed := _links.strike(_outer_point(), 0.65, 10)
	assert_gt(removed.size(), 0)
	assert_lt(_links.layer_link_count(0), outer_before)
	assert_eq(_links.layer_link_count(2), inner_before, "inner layers untouched")


func test_the_cut_is_where_the_ball_hit() -> void:
	var removed := _links.strike(_outer_point(), 0.65, 10)
	assert_gt(removed.size(), 0)
	assert_lt(removed[0].distance_to(_outer_point()), 1.0)

func test_heavier_hits_lose_more_links() -> void:
	var light := _links.strike(_outer_point(), 0.65, 1).size()
	_links.free()
	_links = RaftLinks.new()
	_raft.add_child(_links)
	_links.build(6.0)
	var heavy := _links.strike(_outer_point(), 1.2, 60).size()
	assert_gt(heavy, light)


func test_loss_shrinks_radius_and_mass() -> void:
	var mass_before := _raft.mass()
	_links.strike(_outer_point(), 2.5, 200)
	assert_lt(_links.target_radius(), 6.0)
	assert_lt(_links.mass_fraction(), 1.0)
	_links.settle(10.0)
	assert_almost_eq(_raft.radius, _links.target_radius(), 0.001)
	assert_lt(_raft.mass(), mass_before)
	assert_almost_eq(_raft.mass(), mass_before * _links.mass_fraction(), mass_before * 0.001)


func test_radius_settles_gradually() -> void:
	_links.settle_speed = 0.2
	_links.strike(_outer_point(), 2.5, 200)
	_links.settle(1.0 / 60.0)
	assert_gt(_raft.radius, _links.target_radius(), "has not dropped all the way in one tick")
	assert_lt(_raft.radius, 6.0)


func test_too_small_raft_cannot_hold_its_rider_and_says_so_once() -> void:
	assert_true(_links.can_hold_rider())
	var guard := 0
	while _links.can_hold_rider() and guard < 2500:
		var angle := float(guard) * 2.399963
		var y := 1.0 - 2.0 * fmod(float(guard) * 0.618034, 1.0)
		var ring := sqrt(1.0 - y * y)
		_links.strike(_raft.position + Vector3(cos(angle) * ring, y, sin(angle) * ring) * 6.0, 4.0, 5000)
		guard += 1
	assert_false(_links.can_hold_rider())
	assert_lt(_links.target_radius(), _links.minimum_radius)
	assert_gt(_links.target_radius(), 0.0, "falls off before zero")
	assert_eq(_too_small_events, 1)
	_links.strike(_outer_point(), 4.0, 5000)
	assert_eq(_too_small_events, 1, "raised once")


func test_a_cut_strand_comes_away_as_a_loose_chain_that_drops_and_frees() -> void:
	_links.strike(_outer_point(), 0.65, 1)
	var chains := get_tree().get_nodes_in_group(LooseChain.GROUP)
	var loose: LooseChain = null
	for chain in chains:
		if not (chain as LooseChain).pinned:
			loose = chain
	assert_not_null(loose, "the cut tail is a free rope")
	assert_gt(loose.link_count(), 0)
	var first := loose.link_positions().duplicate()
	for step in 30:
		loose.advance(1.0 / 60.0)
	assert_ne(loose.link_positions()[0], first[0], "it moves")
	for step in 400:
		if loose.finished:
			break
		loose.advance(1.0 / 60.0)
	assert_true(loose.finished, "ends by dropping into the water")


func test_loose_chain_keeps_link_spacing_while_whipping() -> void:
	_links.strike(_outer_point(), 0.65, 1, Vector3(8.0, 0.0, 3.0))
	var loose: LooseChain
	for chain in get_tree().get_nodes_in_group(LooseChain.GROUP):
		if not (chain as LooseChain).pinned:
			loose = chain
	var spacing := RaftLinkMesh.pitch(RaftLinks.LAYER_WIRES[0])
	for step in 20:
		loose.advance(1.0 / 60.0)
	var positions := loose.link_positions()
	for index in positions.size() - 1:
		assert_almost_eq(positions[index].distance_to(positions[index + 1]), spacing, spacing * 0.2)


func test_a_plain_raft_has_no_chain_ends_hanging_off_it() -> void:
	assert_eq(get_tree().get_nodes_in_group(LooseChain.GROUP).size(), 0)


func test_trailing_ends_hang_in_the_water() -> void:
	var links := RaftLinks.new()
	links.trailing_ends = 2
	_raft.add_child(links)
	links.build(6.0)
	var trailing: Array[LooseChain] = []
	for chain in get_tree().get_nodes_in_group(LooseChain.GROUP):
		if (chain as LooseChain).pinned:
			trailing.append(chain)
	assert_gt(trailing.size(), 0)
	for step in 90:
		trailing[0].advance(1.0 / 60.0)
	var lowest := 0.0
	for point in trailing[0].link_positions():
		lowest = minf(lowest, point.y)
	assert_gte(lowest, -3.001, "floats on the water, not under it")


func test_raft_strikes_scale_links_with_impulse() -> void:
	var strikes := RaftStrikes.new()
	add_child_autofree(strikes)
	assert_eq(strikes.links_for_impulse(1.0), 0, "a tap does nothing")
	assert_gt(strikes.links_for_impulse(60.0), strikes.links_for_impulse(12.0))
	assert_lte(strikes.links_for_impulse(1e6), strikes.max_links_per_hit)


func test_trailing_chains_start_on_the_water_not_under_it() -> void:
	var raft := RaftFrame.new()
	raft.radius = 1.5
	add_child_autofree(raft)
	raft.float_at(Vector3(3.0, 0.0, 0.0))
	var links := RaftLinks.new()
	links.trailing_ends = 2
	raft.add_child(links)
	links.build(1.5)
	var chains := get_tree().get_nodes_in_group(LooseChain.GROUP)
	assert_gt(chains.size(), 0, "it has trailing ends")
	for node in chains:
		var points := (node as LooseChain).link_positions()
		for index in range(1, points.size()):
			assert_gte(points[index].y, RaftFrame.WATER_LEVEL, "every link past the anchor starts at or above the surface")
		assert_gt(points[0].y, RaftFrame.WATER_LEVEL - 0.5, "the anchor sits on the raft by the waterline")
