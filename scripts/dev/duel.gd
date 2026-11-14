class_name Duel
extends Node3D
## Two enemies, each on its own raft, fighting each other: a test bed for the brain that tests step
## by hand (`step`) and a scene that plays (and records) by itself.
##
## `-- --duel=shieldman,spearman` picks the pair (default `DEFAULT_PAIR`); `--duel-seconds=<s>` the
## time limit, `--duel-seed=<n>` the brains' dice. The scene ends a moment after one goes in the water, or at the limit, prints the
## `DuelLog` summary and quits, so a Movie Maker recording stops on its own:
## `etk godot --force-windowed --path . --write-movie logs/video/duel.avi --fixed-fps 60 res://scenes/dev/duel.tscn -- --duel=shieldman,spearman`

const ARENA_SCENE_PATH := "res://scenes/environment/drowned_colosseum.tscn"
const CAMERA_RIG_SCENE := preload("res://scenes/camera/player_camera_rig.tscn")
const DEFAULT_PAIR: Array[StringName] = [&"shieldman", &"spearman"]
const START_GAP := 3.0
const SECONDS := 30.0
const AFTER_OUT_SECONDS := 1.5

static var args_override := PackedStringArray()

## False for tests: nothing moves until `step` is called.
var drive_physics := true
var fighters: Array[RaftEnemy] = []
var rafts: Array[RaftFrame] = []
var log: DuelLog
var seconds := SECONDS
var finished := false

var _elapsed := 0.0
var _ended_at := -1.0
var _pair: Array[StringName] = []
var _seed := 11
var _focus: Node3D


static func user_args() -> PackedStringArray:
	return args_override if not args_override.is_empty() else OS.get_cmdline_user_args()


## For tests: a duel between `left` and `right`, stepped by hand.
static func between(left: StringName, right: StringName, seed_value: int = 11) -> Duel:
	var duel := Duel.new()
	duel._seed = seed_value
	duel.drive_physics = false
	duel._pair = [left, right]
	return duel


func _ready() -> void:
	if _pair.is_empty():
		_pair = _pair_from_args()
	if drive_physics:
		_add_arena()
	for side in 2:
		var radius := EnemyArchetypes.by_id(_pair[side]).raft_radius()
		var raft := RaftFrame.new()
		raft.name = "Raft%d" % side
		raft.radius = radius
		add_child(raft)
		raft.float_at(Vector3((radius + START_GAP * 0.5) * (1.0 if side == 1 else -1.0), 0.0, 0.0))
		raft.set_physics_process(drive_physics)
		var links := RaftLinks.new()
		links.name = "Links"
		raft.add_child(links)
		links.build(radius)
		links.set_physics_process(drive_physics)
		rafts.append(raft)
	for side in 2:
		var fighter := RaftEnemy.new()
		fighter.setup(EnemyArchetypes.by_id(_pair[side]), rafts[side], null, _seed + side)
		fighter.name = "%s%d" % [String(_pair[side]).capitalize().replace(" ", ""), side]
		add_child(fighter)
		fighter.set_physics_process(drive_physics)
		fighter.place_on(rafts[side], Vector3.UP, rafts[1 - side].center() - rafts[side].center())
		fighters.append(fighter)
	fighters[0].target = fighters[1]
	fighters[1].target = fighters[0]
	log = DuelLog.new(fighters)
	if drive_physics:
		_add_camera()


func _exit_tree() -> void:
	if log != null:
		log.stop()


## One tick of the whole duel when stepping by hand.
func step(delta: float) -> void:
	for raft in rafts:
		raft.drift(delta)
		var links := raft.get_node_or_null("Links") as RaftLinks
		if links != null:
			links.settle(delta)
	for fighter in fighters:
		if is_instance_valid(fighter) and not fighter.is_out():
			fighter.think(delta)
	for child in get_children():
		if child is ThrownNet:
			(child as ThrownNet)._physics_process(delta)
	_record(delta)


## Steps by hand for `duration` seconds or until it's over.
func run(duration: float, delta: float = 1.0 / 60.0) -> void:
	var ticks := int(duration / delta)
	for tick in ticks:
		step(delta)
		if finished:
			return


func _physics_process(delta: float) -> void:
	if not drive_physics:
		return
	_record(delta)
	if _focus != null:
		_focus.global_position = (fighters[0].global_position + fighters[1].global_position) * 0.5
	if finished:
		print(log.summary())
		get_tree().quit()


func _record(delta: float) -> void:
	if finished:
		return
	_elapsed += delta
	log.sample(_elapsed, rafts)
	if _ended_at < 0.0 and log.any_out():
		_ended_at = _elapsed
	if (_ended_at >= 0.0 and _elapsed - _ended_at >= AFTER_OUT_SECONDS) or _elapsed >= seconds:
		finished = true


func _pair_from_args() -> Array[StringName]:
	var pair: Array[StringName] = []
	pair.assign(DEFAULT_PAIR)
	for arg in user_args():
		if arg.begins_with("--duel="):
			var ids := arg.trim_prefix("--duel=").split(",", false)
			if ids.size() == 2:
				pair = [StringName(ids[0]), StringName(ids[1])]
		elif arg.begins_with("--duel-seed="):
			_seed = arg.trim_prefix("--duel-seed=").to_int()
		elif arg.begins_with("--duel-seconds="):
			seconds = arg.trim_prefix("--duel-seconds=").to_float()
	return pair


func _add_arena() -> void:
	if ResourceLoader.exists(ARENA_SCENE_PATH):
		add_child((load(ARENA_SCENE_PATH) as PackedScene).instantiate())
	else:
		add_child(FallbackArena.build())


func _add_camera() -> void:
	_focus = Node3D.new()
	_focus.name = "DuelFocus"
	add_child(_focus)
	var camera_rig := CAMERA_RIG_SCENE.instantiate() as PlayerCameraRig
	camera_rig.capture_mouse_on_ready = false
	add_child(camera_rig)
	camera_rig.orbit.mouse_degrees_per_pixel = 0.0
	camera_rig.orbit.follow_distance = 13.0
	camera_rig.orbit.orbit_height = 1.0
	camera_rig.orbit.pitch = deg_to_rad(18.0)
	camera_rig.set_target(_focus)
