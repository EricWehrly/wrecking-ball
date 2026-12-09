class_name RoomDirector
extends Node
## Runs a run through its rooms (`RoomSequence`) on a `RaftSandbox`. Room 0 is the arrival: the
## hero, her ball and the water, the camera tilting up from the water to bring the colosseum into
## view, then the curtains drawing back. Riding through them she takes up her mace. Every later
## room puts a few enemies on the water and keeps the gate shut until they are all out; then the
## curtains open, and riding through them fades to the next room. Falling in is a free retry.

enum Phase { INTRO, FIGHTING, CLEARED, TRANSITION }

const HERO_START := Vector3(0.0, 0.0, 4.0)
const GATE_SECONDS := 3.0
const FADE_SECONDS := 0.7
const OPENING_FADE_SECONDS := 1.4
const RETRY_SECONDS := 1.8
const LEFTOVER_SECONDS := 3.0
const HINT_SECONDS := 14.0
const INTRO_DELAY := 1.0
const INTRO_PITCH := deg_to_rad(70.0)
## How far past the curtains the raft's centre is when she counts as through, and how deep into the
## passage before the next room fades in.
const THROUGH_CURTAINS := 0.3
const TRANSITION_DEPTH := 10.0

var sandbox: RaftSandbox
var gate: CurtainGate
var bounds: ArenaBounds
var fade: ScreenFade
var phase := Phase.INTRO
var room_index := 0
## The orbit pitch the camera settles into once the intro tilt is done.
var resting_pitch := deg_to_rad(24.0)

var _passed_gate := false
var _container: Node3D


func _enter_tree() -> void:
	EventBus.subscribe(BoutEnded, _on_bout_ended)


func _exit_tree() -> void:
	EventBus.unsubscribe(BoutEnded, _on_bout_ended)


## Begins the run at `first_room`. `intro_seconds` is how long the opening tilt takes (0: none, the
## curtains are already drawing back).
func start(p_sandbox: RaftSandbox, intro_seconds: float, first_room: int) -> void:
	sandbox = p_sandbox
	gate = (sandbox.arena as DrownedColosseum).gate() if sandbox.arena is DrownedColosseum else null
	bounds = ArenaBounds.new()
	bounds.name = "ArenaBounds"
	bounds.gate = gate
	sandbox.add_child(bounds)
	fade = ScreenFade.attach(sandbox.camera_rig.camera)
	if first_room > 0:
		sandbox.rig.set_equipped(true, true)
		_set_up_room(first_room)
		return
	_set_up_room(0)
	_play_arrival(intro_seconds)


func gate_is_open() -> bool:
	return bounds != null and bounds.gate_is_open()


## Sets room `index` up now: the hero back at her start, the room's enemies on the water, the gate
## shut (open for an empty room once it has been opened).
func enter_room(index: int) -> void:
	_set_up_room(index)


func _physics_process(_delta: float) -> void:
	if phase != Phase.CLEARED:
		return
	var depth := _depth_past_facade()
	if not _passed_gate and depth > -CurtainGate.CURTAIN_Z + THROUGH_CURTAINS:
		_passed_gate = true
		EventBus.emit(GatePassed.new(room_index))
		if not sandbox.rig.equipped:
			_take_up_mace()
	if depth > TRANSITION_DEPTH:
		_go_to_room(room_index + 1, 0.0)


## Metres the hero's raft centre is beyond the gate's facade, into the passage.
func _depth_past_facade() -> float:
	return ColosseumLayout.gate_front_z() - sandbox.raft.center().z


func _play_arrival(intro_seconds: float) -> void:
	phase = Phase.INTRO
	if intro_seconds <= 0.0:
		_open_gate_for_arrival()
		return
	fade.darkness = 1.0
	fade.fade_to(0.0, OPENING_FADE_SECONDS)
	await get_tree().create_timer(INTRO_DELAY).timeout
	var tilt := create_tween()
	tilt.tween_property(sandbox.camera_rig.orbit, "pitch", resting_pitch, intro_seconds) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tilt.finished
	_open_gate_for_arrival()


func _open_gate_for_arrival() -> void:
	phase = Phase.CLEARED
	if gate != null:
		gate.open(GATE_SECONDS)
	_show_hint(RoomSequence.room(0).hint)


func _take_up_mace() -> void:
	sandbox.rig.set_equipped(true)
	EventBus.emit(MaceEquipped.new())
	_show_hint("")


func _set_up_room(index: int) -> void:
	room_index = index
	_passed_gate = false
	var spec := RoomSequence.room(index)
	_remove_room_nodes()
	if gate != null:
		gate.close(0.0)
	_place_hero(HERO_START if index > 0 else Vector3.ZERO)
	sandbox.walker.wounds.heal_all()
	_container = Node3D.new()
	_container.name = "Room%d" % index
	sandbox.add_child(_container)
	sandbox.enemies = EnemyRafts.spawn_ring(_container, sandbox.raft, sandbox.walker, sandbox.rig,
		spec.enemy_ids, spec.armed, spec.gap, spec.spread_degrees)
	if sandbox.enemies.is_empty():
		sandbox.bout.stand_down()
		phase = Phase.INTRO if index == 0 else Phase.CLEARED
		if index > 0 and gate != null:
			gate.open(GATE_SECONDS)
	else:
		sandbox.bout.start(sandbox.walker, sandbox.enemies)
		phase = Phase.FIGHTING
	if index > 0:
		_show_hint(spec.hint)
	EventBus.emit(RoomStarted.new(index))


func _remove_room_nodes() -> void:
	if _container == null or not is_instance_valid(_container):
		return
	sandbox.remove_child(_container)
	_container.queue_free()
	_container = null


## The hero and her ball back at `at`, still and upright, the camera already on her.
func _place_hero(at: Vector3) -> void:
	var raft := sandbox.raft
	raft.float_at(at)
	raft.velocity = Vector3.ZERO
	raft.spin = Vector3.ZERO
	raft.bob = 0.0
	raft.bob_velocity = 0.0
	sandbox.walker.place_on(raft, Vector3.UP, Vector3.FORWARD)
	sandbox.rig.attach(sandbox.walker)
	raft.reset_physics_interpolation()
	sandbox.walker.reset_physics_interpolation()
	sandbox.camera_rig.orbit.snap_to_target()


func _on_bout_ended(event: BoutEnded) -> void:
	if phase != Phase.FIGHTING:
		return
	if event.won:
		_clear_room()
	else:
		_show_hint("In the water. Try again.")
		_go_to_room(room_index, RETRY_SECONDS)


func _clear_room() -> void:
	phase = Phase.CLEARED
	if gate != null:
		gate.open(GATE_SECONDS)
	EventBus.emit(RoomCleared.new(room_index))
	_show_hint("The gate is open. Roll on through.")
	get_tree().create_timer(LEFTOVER_SECONDS).timeout.connect(_free_leftovers.bind(_container))


## The defeated enemies' rafts, once they have sunk out of sight.
func _free_leftovers(container: Node3D) -> void:
	if container == null or not is_instance_valid(container) or container != _container:
		return
	if phase == Phase.TRANSITION:
		return
	sandbox.remove_child(_container)
	_container.queue_free()
	_container = null


## Fades out (after `delay`), sets room `index` up, fades back in.
func _go_to_room(index: int, delay: float) -> void:
	if phase == Phase.TRANSITION:
		return
	phase = Phase.TRANSITION
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	await fade.fade_to(1.0, FADE_SECONDS)
	_set_up_room(index)
	await fade.fade_to(0.0, FADE_SECONDS)


func _show_hint(text: String) -> void:
	EventBus.emit(HintChanged.new(text, HINT_SECONDS if not text.is_empty() else 0.0))
