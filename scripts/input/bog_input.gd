class_name BogInput
extends RefCounted
## The game's input composition root: builds and registers the GUIDE contexts, mounts the persisted
## rebinds and the last-used-device tracker, enables the always-on contexts and turns the actions
## the rest of the game cares about into EventBus intents. Mounted once by the `InputManager`
## autoload; every call after the first is a no-op.
##
## Intents raised: `PauseMenuRequested`.
##
## Nothing here subscribes to the EventBus: tests reset the bus, which would silently drop it.

static var _mounted := false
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
	GameplayInputScheme.disable()
	InputBindings.unmount()
	InterfaceStack.reset()


static func _connect_intents() -> void:
	_menu_resolver = MenuIntentResolver.new()
	_menu_resolver.connect_actions(MenuInputScheme.toggle_action, MenuInputScheme.close_action, _request_pause_menu)


static func _disconnect_intents() -> void:
	_menu_resolver = null


static func _request_pause_menu() -> void:
	EventBus.emit(PauseMenuRequested.new())
