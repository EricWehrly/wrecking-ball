class_name BogInput
extends RefCounted
## Bog's input composition root: builds and registers the GUIDE contexts, mounts the persisted
## rebinds and the last-used-device tracker, enables the always-on contexts and turns the actions
## the rest of the game cares about into EventBus intents. Mounted once by the `InputManager`
## autoload; every call after the first is a no-op.
##
## Intents raised: `PauseMenuRequested`, `BallResetRequested`. The build-menu key is handled here
## (it swaps this class's own contexts) and announced with `BuildMenuToggled` after the swap.
##
## Nothing here subscribes to the EventBus: tests reset the bus, which would silently drop it.

static var _mounted := false
static var _build_menu_open := false
static var _menu_resolver: MenuIntentResolver


static func mount(host: Node) -> void:
	if _mounted:
		return
	_mounted = true
	BogInputContexts.register_builders()
	InputContexts.ensure_all()
	InputBindings.mount()
	ActiveInputDevice.mount(host)
	GameplayInputScheme.enable()
	MenuInputScheme.enable()
	_connect_intents()


## Tests only: forget the mount so a test can mount against fresh state.
static func unmount() -> void:
	if not _mounted:
		return
	_mounted = false
	_disconnect_intents()
	if _build_menu_open:
		set_build_menu_open(false)
	GameplayInputScheme.disable()
	BuildMenuInputScheme.disable()
	InputBindings.unmount()
	InterfaceStack.reset()


static func is_build_menu_open() -> bool:
	return _build_menu_open


## Swaps gameplay input for the build menu's (and back) and announces it.
static func set_build_menu_open(open: bool) -> void:
	if open == _build_menu_open:
		return
	_build_menu_open = open
	if open:
		GameplayInputScheme.disable()
		BuildMenuInputScheme.enable()
		InterfaceStack.open(_close_build_menu)
	else:
		BuildMenuInputScheme.disable()
		GameplayInputScheme.enable()
		InterfaceStack.close(_close_build_menu)
	EventBus.emit(BuildMenuToggled.new(open))


static func _connect_intents() -> void:
	_menu_resolver = MenuIntentResolver.new()
	_menu_resolver.connect_actions(MenuInputScheme.toggle_action, MenuInputScheme.close_action, _request_pause_menu)
	GameplayInputScheme.reset_action.just_triggered.connect(_on_reset_pressed)
	MenuInputScheme.build_menu_toggle_action.just_triggered.connect(_on_build_menu_toggle_pressed)


static func _disconnect_intents() -> void:
	GameplayInputScheme.reset_action.just_triggered.disconnect(_on_reset_pressed)
	MenuInputScheme.build_menu_toggle_action.just_triggered.disconnect(_on_build_menu_toggle_pressed)
	_menu_resolver = null


static func _request_pause_menu() -> void:
	EventBus.emit(PauseMenuRequested.new())


static func _on_reset_pressed() -> void:
	EventBus.emit(BallResetRequested.new())


static func _on_build_menu_toggle_pressed() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.paused:
		return
	set_build_menu_open(not _build_menu_open)


static func _close_build_menu() -> void:
	set_build_menu_open(false)
