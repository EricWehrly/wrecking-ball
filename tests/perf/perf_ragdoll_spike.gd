extends GutTest
## Ragdoll measurements for docs/RAGDOLL_SPIKE.md. Not part of the regular suite (the `perf_` prefix keeps GUT from
## collecting it).
## Run: etk test --timeout 3000 --test-path res://tests/perf/perf_ragdoll_spike.gd -gconfig= -- --fixed-fps 60
## (`--fixed-fps` makes frames run back to back, so the wall time between two physics frames is the cost of one tick.)
## Settings (environment): RAGDOLL_SPIKE_SETS (approach,collide,policy,shot,ball,gravity,spawn,stream; default all),
## RAGDOLL_SPIKE_RUNS (repeats, per-field median, default 3), RAGDOLL_SPIKE_COUNTS (override the N list),
## RAGDOLL_SPIKE_ONLY (substring filter on config ids), RAGDOLL_SPIKE_TAG (output suffix, for runs under a
## different override.cfg).

const DEFAULT_SETS := "approach,collide,policy,shot,ball,gravity,spawn,stream"
const DEFAULT_COUNTS := [1, 10, 25, 50, 100, 200]
const FREEZE_NAMES := ["KEEP_STATIC", "GHOST", "BAKE"]

var _harness: RagdollSpikeHarness
var _rows: Array[Dictionary] = []
var _only: String = ""
var _runs: int = 3
var _tag: String = ""


func test_ragdoll_spike() -> void:
	_runs = int(_env("RAGDOLL_SPIKE_RUNS", "3"))
	_only = _env("RAGDOLL_SPIKE_ONLY", "")
	_tag = _env("RAGDOLL_SPIKE_TAG", "")
	var sets := _env("RAGDOLL_SPIKE_SETS", DEFAULT_SETS).split(",")
	_harness = RagdollSpikeHarness.new()
	add_child_autofree(_harness)
	_harness.begin()
	for set_name in sets:
		await call("_set_" + set_name)
	_harness.finish()
	assert_gt(_rows.size(), 0)


# --- experiment sets -------------------------------------------------------------------------------

func _set_approach() -> void:
	var configs := [
		_config("alive_nodes", {"approach": "alive"}),
		_config("alive_body", {"approach": "alive_body"}),
		_config("pseudo_1", {"bones": 1}),
		_config("pseudo_3", {"bones": 3}),
		_config("rigid_6", {"bones": 6}),
		_config("rigid_11", {"bones": 11}),
		_config("rigid_15", {"bones": 15}),
		_config("rigid_22", {"bones": 22}),
		_config("pbs_11", {"approach": "skeleton", "bones": 11}),
		_config("pbs_15", {"approach": "skeleton", "bones": 15}),
		_config("pbs_22", {"approach": "skeleton", "bones": 22}),
	]
	await _run_settle_set("approach", configs, DEFAULT_COUNTS)


func _set_collide() -> void:
	var configs: Array[Dictionary] = []
	for bones in [6, 11, 15]:
		for collide in [false, true]:
			configs.append(_config("rigid_%d_collide_%s" % [bones, "on" if collide else "off"], {"bones": bones, "collide": collide}))
	await _run_settle_set("collide", configs, [25, 50, 100, 200])


func _set_dense() -> void:
	var configs: Array[Dictionary] = []
	for bones in [6, 11]:
		for collide in [false, true]:
			configs.append(_config("dense_rigid_%d_collide_%s" % [bones, "on" if collide else "off"], {"bones": bones, "collide": collide, "spacing": 0.45}))
	await _run_settle_set("dense", configs, [25, 50, 100])


func _set_pseudo() -> void:
	var configs := [
		_config("pseudo_1", {"bones": 1}),
		_config("pseudo_3", {"bones": 3}),
	]
	await _run_settle_set("pseudo", configs, DEFAULT_COUNTS)


func _set_policy() -> void:
	var configs: Array[Dictionary] = [
		_config("base", {}),
		_config("damp_none", {"linear_damp": 0.0, "angular_damp": 0.0}),
		_config("damp_mid", {"linear_damp": 0.3, "angular_damp": 2.0}),
		_config("damp_high", {"linear_damp": 1.0, "angular_damp": 5.0}),
		_config("no_sleep", {"can_sleep": false}),
		_config("joints_pin", {"joint_style": RagdollConfig.JointStyle.ALL_PIN}),
		_config("joints_cone", {"joint_style": RagdollConfig.JointStyle.ALL_CONE_TWIST}),
		_config("joints_6dof", {"joint_style": RagdollConfig.JointStyle.ALL_SIX_DOF}),
		_config("continuous_cd", {"continuous": true}),
		_config("collide_on", {"collide": true}),
	]
	for mode in 3:
		configs.append(_config("freeze_" + FREEZE_NAMES[mode], {"freeze": mode}))
	await _run_settle_set("policy", configs, [50, 100])


func _set_shot() -> void:
	var rows: Array[Dictionary] = []
	for bones in [6, 11, 15, 22]:
		for collide in [false, true]:
			rows.append({"id": "rigid_%d_collide_%s" % [bones, "on" if collide else "off"], "opts": {"bones": bones, "collide": collide}, "counts": [10, 50]})
	rows.append({"id": "pbs_15", "opts": {"approach": "skeleton", "bones": 15}, "counts": [10, 50]})
	rows.append({"id": "pseudo_3", "opts": {"bones": 3}, "counts": [10, 50]})
	rows.append({"id": "rigid_11_thin_floor", "opts": {"bones": 11}, "counts": [50], "thin": true, "down": true})
	rows.append({"id": "rigid_11_thin_floor_ccd", "opts": {"bones": 11, "continuous": true}, "counts": [50], "thin": true, "down": true})
	rows.append({"id": "rigid_11_thin_floor_damp", "opts": {"bones": 11, "linear_damp": 0.0, "angular_damp": 0.0}, "counts": [50], "thin": true, "down": true})
	for entry in rows:
		if not _wanted(entry.id):
			continue
		for count in _counts(entry.counts):
			var row := await _median(
				func() -> Dictionary:
					return await _harness.run_shot(RagdollSpikeHarness.options(entry.opts), count, entry.get("thin", false), entry.get("down", false))
			)
			_record("shot", entry.id, count, row)


func _set_shotshare() -> void:
	var rows: Array[Dictionary] = []
	for bones in [11, 15, 22]:
		for share in [1.0, 0.4, 0.0]:
			rows.append({"id": "rigid_%d_hit_share_%.1f" % [bones, share], "opts": {"bones": bones, "shot_share": share}, "counts": [50]})
	for entry in rows:
		if not _wanted(entry.id):
			continue
		for count in _counts(entry.counts):
			var row := await _median(
				func() -> Dictionary:
					return await _harness.run_shot(RagdollSpikeHarness.options(entry.opts), count)
			)
			_record("shotshare", entry.id, count, row)


func _set_ball() -> void:
	var balls := [[0.5, 1.0], [1.0, 5.0], [1.6, 41.0]]
	var configs: Array[Dictionary] = [
		_config("no_dolls", {"bones": 11}),
		_config("rigid_6_collide_on", {"bones": 6, "collide": true}),
		_config("rigid_11_collide_off", {"bones": 11}),
		_config("rigid_11_collide_on", {"bones": 11, "collide": true}),
		_config("rigid_15_collide_on", {"bones": 15, "collide": true}),
		_config("pseudo_3_collide_on", {"bones": 3, "collide": true}),
	]
	for entry in configs:
		if not _wanted(entry.id):
			continue
		var count := 0 if entry.id == "no_dolls" else int(_env("RAGDOLL_SPIKE_PILE", "50"))
		for ball in balls:
			var row := await _median(
				func() -> Dictionary:
					return await _harness.run_ball_pile(RagdollSpikeHarness.options(entry.opts), count, ball[0], ball[1])
			)
			row["ball_radius"] = ball[0]
			row["ball_mass"] = ball[1]
			_record("ball", entry.id, int(ball[0] * 100.0), row)


func _set_gravity() -> void:
	var orientations := {
		"identity": Basis.IDENTITY,
		"x90": Basis(Vector3.RIGHT, deg_to_rad(90.0)),
		"diag120": Basis(Vector3(1, 1, 1).normalized(), deg_to_rad(120.0)),
	}
	var modes := {
		"engine_control": [RagdollConfig.GravityMode.ENGINE, false],
		"gravity_body": [RagdollConfig.GravityMode.GRAVITY_BODY, false],
		"batched": [RagdollConfig.GravityMode.BATCHED, false],
		"area": [RagdollConfig.GravityMode.ENGINE, true],
	}
	for orientation_name in orientations:
		for mode_name in modes:
			var id: String = "%s_%s" % [mode_name, orientation_name]
			if not _wanted(id):
				continue
			for count in _counts([50, 100]):
				var opts := RagdollSpikeHarness.options({"bones": 11, "gravity_mode": modes[mode_name][0]})
				var row := await _median(
					func() -> Dictionary:
						return await _harness.run_gravity(opts, count, orientations[orientation_name], modes[mode_name][1])
				)
				_record("gravity", id, count, row)


func _set_spawn() -> void:
	for bones in [6, 11, 15, 22]:
		var id := "rigid_%d" % bones
		if not _wanted(id):
			continue
		for count in _counts([20, 50]):
			var row := await _median(
				func() -> Dictionary:
					return await _harness.run_spawn(RagdollSpikeHarness.options({"bones": bones}), count)
			)
			_record("spawn", id, count, row)


func _set_stream() -> void:
	var streams := {
		"unmanaged_no_pool": [_budget(0, RagdollBudgetConfig.Overflow.FREEZE_OLDEST, 0, 0.0, 0.0), false],
		"unmanaged_pool": [_budget(0, RagdollBudgetConfig.Overflow.FREEZE_OLDEST, 0, 0.0, 0.0), true],
		"freeze_on_sleep_bake": [_budget(0, RagdollBudgetConfig.Overflow.FREEZE_OLDEST, 2, 0.3, 4.0), true],
		"cap30_freeze_bake": [_budget(30, RagdollBudgetConfig.Overflow.FREEZE_OLDEST, 2, 0.3, 4.0), true],
		"cap30_freeze_ghost": [_budget(30, RagdollBudgetConfig.Overflow.FREEZE_OLDEST, 1, 0.3, 4.0), true],
		"cap30_freeze_static": [_budget(30, RagdollBudgetConfig.Overflow.FREEZE_OLDEST, 0, 0.3, 4.0), true],
		"cap30_release": [_budget(30, RagdollBudgetConfig.Overflow.RELEASE_OLDEST, 2, 0.3, 4.0), true],
		"cap15_freeze_bake": [_budget(15, RagdollBudgetConfig.Overflow.FREEZE_OLDEST, 2, 0.3, 4.0), true],
	}
	for id in streams:
		if not _wanted(id):
			continue
		for rate in _counts([10, 30]):
			var opts := RagdollSpikeHarness.options({"bones": 11})
			var entry: Array = streams[id]
			var row := await _median(
				func() -> Dictionary:
					return await _harness.run_stream(opts, entry[0], entry[1], float(rate), 20.0)
			)
			_record("stream", id, rate, row)


# --- plumbing --------------------------------------------------------------------------------------

func _config(id: String, overrides: Dictionary) -> Dictionary:
	return {"id": id, "opts": overrides}


func _budget(max_active: int, overflow: RagdollBudgetConfig.Overflow, freeze_mode: int, asleep: float, age: float) -> RagdollBudgetConfig:
	var config := RagdollBudgetConfig.new()
	config.max_active = max_active
	config.overflow = overflow
	config.freeze_mode = freeze_mode
	config.freeze_after_asleep_seconds = asleep
	config.freeze_after_age_seconds = age
	config.max_frozen = 150
	return config


func _wanted(id: String) -> bool:
	return _only == "" or id.contains(_only)


func _counts(defaults: Array) -> Array:
	var override := _env("RAGDOLL_SPIKE_COUNTS", "")
	if override == "":
		return defaults
	var result: Array = []
	for part in override.split(","):
		result.append(int(part))
	return result


func _run_settle_set(set_name: String, configs: Array, counts: Array) -> void:
	for entry in configs:
		if not _wanted(entry.id):
			continue
		for count in _counts(counts):
			var opts := RagdollSpikeHarness.options(entry.opts)
			var row := await _median(
				func() -> Dictionary:
					return await _harness.run_settle(opts, count)
			)
			_record(set_name, entry.id, count, row)


func _record(set_name: String, id: String, count: int, row: Dictionary) -> void:
	row["set"] = set_name
	row["id"] = id
	row["n"] = count
	_rows.append(row)
	print("RAGDOLLSPIKE ", JSON.stringify(row))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://logs/perf"))
	var stem := "ragdoll_spike" + ("_" + _tag if _tag != "" else "")
	var file := FileAccess.open("res://logs/perf/%s.json" % stem, FileAccess.WRITE)
	file.store_string(JSON.stringify(_rows, "  "))
	file.close()


## Runs `scenario` `_runs` times; each numeric field becomes the median across runs, other fields come from the
## first run.
func _median(scenario: Callable) -> Dictionary:
	var results: Array[Dictionary] = []
	for run in _runs:
		results.append(await scenario.call())
	var merged := results[0].duplicate()
	for key in merged:
		if typeof(merged[key]) == TYPE_FLOAT or typeof(merged[key]) == TYPE_INT:
			var values: Array = []
			for result in results:
				values.append(result[key])
			values.sort()
			merged[key] = values[values.size() / 2]
	return merged


func _env(name: String, fallback: String) -> String:
	var value := OS.get_environment(name)
	return value if value != "" else fallback
