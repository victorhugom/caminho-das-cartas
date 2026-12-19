class_name LoadingScreen extends CanvasLayer
## Loading screen between scenes (background load of `Globals.next_scence_path`).
## Open-world fase 0: EVERY status of the threaded load is handled. Before, `THREAD_LOAD_INVALID_RESOURCE` fell out of the
## `match` and the screen stayed forever; `FAILED` only printed. Now a failure is reported (push_error) and the game falls
## back to the lobby once; if even the lobby cannot load it stops asking (no infinite loop) and says so.

## what to do with a status of `ResourceLoader.load_threaded_get_status`
enum Outcome { WAIT, CHANGE, FAILED }

const FALLBACK_SCENE := "res://levels/lobby.tscn"

@onready var loading_sprite: AnimatedSprite2D = $CenterContainer/LoadingSprite

var loading_status : int
var progress : Array[float]
## the scene that could not be loaded (probe for tests/telemetry) and whether the screen already fell back / gave up
var failed_path := ""
var fell_back := false
var gave_up := false


## The decision alone (testable): LOADED changes scene, IN_PROGRESS waits, anything else (FAILED, INVALID_RESOURCE, an
## unknown value) is a failure.
static func outcome_for(status: int) -> Outcome:
	match status:
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return Outcome.WAIT
		ResourceLoader.THREAD_LOAD_LOADED:
			return Outcome.CHANGE
		_:
			return Outcome.FAILED


## Where to go after `path` failed: the lobby once; "" = give up (the lobby itself failed, or the fallback was already tried).
static func fallback_after_failure(path: String, already_fell_back: bool) -> String:
	if already_fell_back or path == FALLBACK_SCENE:
		return ""
	return FALLBACK_SCENE


func _ready() -> void:
	# Request to load the target scene:
	loading_sprite.play("default")

	var parent_size = loading_sprite.get_parent().get_rect().size
	loading_sprite.position = parent_size / 2 - Vector2(128,128)

	_request(Globals.next_scence_path)


func _request(path: String) -> void:
	var error := ResourceLoader.load_threaded_request(path)
	if error != OK:
		_on_failed(path)  # the request itself was refused (bad path / loader busy): the status would never advance


func _process(_delta: float) -> void:
	if gave_up:
		return
	# Update the status:
	loading_status = ResourceLoader.load_threaded_get_status(Globals.next_scence_path, progress)

	# Check the loading status:
	match outcome_for(loading_status):
		Outcome.WAIT:
			if not progress.is_empty():
				print_debug("%s loading scene in bkg: %s" %[Time.get_time_string_from_system(), progress[0] * 100])
		Outcome.CHANGE:
			# When done loading, change to the target scene:
			var next_screen_packed := ResourceLoader.load_threaded_get(Globals.next_scence_path) as PackedScene
			if next_screen_packed == null:
				_on_failed(Globals.next_scence_path)
				return
			get_tree().change_scene_to_packed(next_screen_packed)
		Outcome.FAILED:
			_on_failed(Globals.next_scence_path)


## A scene could not be loaded: say which one, fall back to the lobby ONCE, and never loop.
func _on_failed(path: String) -> void:
	failed_path = path
	push_error("LoadingScreen: could not load '%s' (status %d)" % [path, loading_status])
	var target := fallback_after_failure(path, fell_back)
	if target == "":
		gave_up = true  # the fallback failed too: stop here instead of asking forever
		return
	fell_back = true
	Globals.next_scence_path = target
	_request(target)
