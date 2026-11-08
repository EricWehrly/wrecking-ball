extends GutTest
## Gun-count x attachment-mode measurements for docs/GUN_SPIKE.md. Not part of the regular suite (the `perf_` prefix
## keeps GUT from collecting it).
## Run: etk test --timeout 3000 --test-path res://tests/perf/perf_gun_spike.gd -gconfig= -- --fixed-fps 60
## (`--fixed-fps` makes frames run back to back, so the wall time between two physics frames is the cost of one tick;
## Godot's own TIME_PHYSICS_PROCESS monitor only refreshes about once a second.)
## Settings (environment): GUN_SPIKE_COUNTS (default 0,25,50,100,200,400), GUN_SPIKE_MODES (GunRig.Mode indices,
## default 0,1,2,3), GUN_SPIKE_RUNS (drive repeats, median by p95, default 3), GUN_SPIKE_SCENARIOS
## (drive,climb,gravity,attach), GUN_SPIKE_OUT (output stem under logs/perf).

const DEFAULT_COUNTS := "0,25,50,100,200,400"
const DEFAULT_MODES := "0,1,2,3"
const DEFAULT_SCENARIOS := "drive,climb,gravity,attach"
const CLIMB_ANGLES := [40.0, 50.0]

var _harness: GunSpikeHarness
var _rows: Array[Dictionary] = []


func test_gun_spike() -> void:
	var counts := _int_list(_env("GUN_SPIKE_COUNTS", DEFAULT_COUNTS))
	var modes := _int_list(_env("GUN_SPIKE_MODES", DEFAULT_MODES))
	var scenarios := _env("GUN_SPIKE_SCENARIOS", DEFAULT_SCENARIOS).split(",")
	var runs := int(_env("GUN_SPIKE_RUNS", "3"))
	var stem := _env("GUN_SPIKE_OUT", "gun_spike")
	_harness = GunSpikeHarness.new()
	add_child_autofree(_harness)
	_harness.begin()
	for mode in modes:
		for count in counts:
			if count == 0 and mode != modes[0]:
				continue
			var row := {"mode": _harness.mode_name(mode), "count": count}
			if "drive" in scenarios:
				row.merge(await _median_drive(mode, count, runs))
			if "climb" in scenarios:
				for angle in CLIMB_ANGLES:
					var climb := await _harness.run_climb(mode, count, angle)
					row["climbed_%d" % angle] = climb.climbed
					row["peak_%d" % angle] = climb.peak_over_ramp
			if "gravity" in scenarios:
				row.merge(await _harness.run_gravity(mode, count))
			if "attach" in scenarios:
				row.merge(await _harness.run_attach_cost(mode, count))
			_rows.append(row)
			print("GUNSPIKE ", JSON.stringify(row))
			_write_outputs(stem)
	_harness.finish()
	assert_gt(_rows.size(), 0)


func _median_drive(mode: GunRig.Mode, count: int, runs: int) -> Dictionary:
	var results: Array[Dictionary] = []
	for run in runs:
		results.append(await _harness.run_drive(mode, count))
	results.sort_custom(_by_p95)
	return results[results.size() / 2]


func _by_p95(first: Dictionary, second: Dictionary) -> bool:
	return first.ms_p95 < second.ms_p95


func _write_outputs(stem: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://logs/perf"))
	var json := FileAccess.open("res://logs/perf/%s.json" % stem, FileAccess.WRITE)
	json.store_string(JSON.stringify(_rows, "  "))
	json.close()
	var markdown := FileAccess.open("res://logs/perf/%s.md" % stem, FileAccess.WRITE)
	markdown.store_string(_tables())
	markdown.close()


func _tables() -> String:
	var text := "Machine: %s, %s, Godot %s, %s\n\n" % [
		OS.get_processor_name(), RenderingServer.get_video_adapter_name(),
		Engine.get_version_info().string, ProjectSettings.get_setting("physics/3d/physics_engine", ""),
	]
	var specs := [
		["Physics tick p50 (ms), driving", "ms_p50", "%.2f"],
		["Physics tick p95 (ms), driving", "ms_p95", "%.2f"],
		["Physics tick max (ms), driving", "ms_max", "%.2f"],
		["Distance driven in 4 s (m)", "distance", "%.1f"],
		["Height wobble while rolling, std dev of centre height (m)", "y_std", "%.4f"],
		["Sideways drift in 4 s (m)", "lateral", "%.2f"],
		["Fraction of ticks grounded", "grounded_fraction", "%.2f"],
		["Climbs the 40 degree ramp", "climbed_40", "%s"],
		["Climbs the 50 degree ramp (should not)", "climbed_50", "%s"],
		["Peak height over ramp height, 40 degrees", "peak_40", "%.2f"],
		["Peak height over ramp height, 50 degrees", "peak_50", "%.2f"],
		["Rest height of the ball centre (m)", "rest_height", "%.3f"],
		["Rest height spread across rotated gravity (m)", "rest_height_spread", "%.4f"],
		["Largest creep while resting (m in 2 s)", "max_creep", "%.3f"],
		["Fell asleep at rest (of 3 orientations)", "slept_of_3", "%d"],
		["Forward-distance spread across rotated gravity (fraction)", "travel_spread_fraction", "%.3f"],
		["Build N guns at once (ms)", "fill_ms", "%.1f"],
		["Attach the Nth gun (ms)", "add_one_ms", "%.1f"],
	]
	for spec in specs:
		text += _table(spec[0], spec[1], spec[2])
	return text


func _table(title: String, key: String, format: String) -> String:
	var modes: Array[String] = []
	var counts: Array[int] = []
	for row in _rows:
		if not modes.has(row.mode):
			modes.append(row.mode)
		if not counts.has(row.count):
			counts.append(row.count)
	counts.sort()
	if _rows.is_empty() or not _rows[0].has(key):
		return ""
	var text := "**%s**\n\n| N | %s |\n|---|%s\n" % [title, " | ".join(modes), "---|".repeat(modes.size())]
	for count in counts:
		var cells: Array[String] = []
		for mode in modes:
			cells.append(_cell(mode, count, key, format))
		text += "| %d | %s |\n" % [count, " | ".join(cells)]
	return text + "\n"


func _cell(mode: String, count: int, key: String, format: String) -> String:
	for row in _rows:
		if row.mode == mode and row.count == count and row.has(key):
			return format % row[key]
	if count == 0:
		for row in _rows:
			if row.count == 0 and row.has(key):
				return format % row[key]
	return "-"


func _env(name: String, fallback: String) -> String:
	var value := OS.get_environment(name)
	return value if value != "" else fallback


func _int_list(text: String) -> Array[int]:
	var result: Array[int] = []
	for part in text.split(","):
		result.append(int(part))
	return result
