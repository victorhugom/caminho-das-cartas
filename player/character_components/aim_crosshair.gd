class_name AimCrosshair extends CanvasLayer
## The aiming crosshair: a small white pixel-art cross with a dark outline, drawn at the REAL mouse position in screen
## space (so it scales with the viewport and never depends on the camera or the orbiting card). It is the ONLY cursor
## system of the gameplay: while the player has control it hides the OS cursor and shows the crosshair; in menus, the
## pause screen, dialogs, the death screen, over interactive UI and on touch it hides itself and restores the
## conventional cursor. The card shows where shots are BORN; the crosshair shows where the player is AIMING.

## Pixels (viewport units) between the pointer and the start of each arm, and the arm length.
const GAP := 2
const ARM := 4
const OUTLINE := Color(0.05, 0.03, 0.1, 0.95)
const INK := Color(1, 1, 1, 1)

## The aim whose cursor this follows (also tells whether the mouse is a valid aim device).
var card_aim: CardAim
## The owner of the control: the crosshair hides while it cannot process (pause, dialog, deck builder) or is dying.
var subject: Node
## State probes for tests and scenarios.
var crosshair_visible := false
var touch_mode := false
## where the crosshair is drawn (viewport coordinates); equals the cursor, hotspot = centre of the centre pixel
var draw_position := Vector2.ZERO
## draw_position rounded to 0.01 px (stable text for scenario probes)
var draw_position_rounded: Vector2:
	get:
		return draw_position.snapped(Vector2(0.01, 0.01))
## the OS cursor mode this wants right now (HIDDEN while the crosshair shows, VISIBLE otherwise)
var wanted_mouse_mode := Input.MOUSE_MODE_VISIBLE

var _art: _CrosshairArt


func _init() -> void:
	layer = 127
	process_mode = Node.PROCESS_MODE_ALWAYS  # must keep watching while the game is paused or the player is disabled


func _ready() -> void:
	_art = _CrosshairArt.new()
	_art.name = "Art"
	add_child(_art)
	_art.visible = false


func _exit_tree() -> void:
	if Player.reparenting:
		return
	if not deterministic_run():
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _input(event: InputEvent) -> void:
	# touch -> touch mode (no crosshair); a REAL mouse event (not one emulated from touch) leaves it
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		touch_mode = true
	elif event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		if not (CardAim.deterministic_input and event.device != CardAim.SCRIPTED_DEVICE):
			touch_mode = false


func _process(_delta: float) -> void:
	var cursor := card_aim.cursor_view_position() if card_aim else get_viewport().get_mouse_position()
	var show := should_show(cursor)
	crosshair_visible = show
	draw_position = cursor
	_art.visible = show
	if show:
		_art.position = cursor
	wanted_mouse_mode = Input.MOUSE_MODE_HIDDEN if show else Input.MOUSE_MODE_VISIBLE
	if not deterministic_run() and Input.mouse_mode != wanted_mouse_mode:
		Input.set_mouse_mode(wanted_mouse_mode)


## Should the crosshair (and not the OS cursor) be what the player sees right now?
func should_show(cursor: Vector2) -> bool:
	return _aim_allows() and _subject_allows() and _view_allows(cursor)


## The aim device is a mouse that can be located (never on touch / mobile / stick aiming).
func _aim_allows() -> bool:
	if OS.has_feature("mobile") or touch_mode or card_aim == null:
		return false
	return card_aim.aim_source == CardAim.AimSource.MOUSE and card_aim.cursor_available()


## The player is in control: not paused, not in a dialog or the deck builder (the player stops processing), not dying.
func _subject_allows() -> bool:
	if subject == null:
		return true
	if not subject.is_inside_tree() or not subject.can_process():
		return false
	return not ("is_dying" in subject and subject.is_dying)


## The cursor is over the game and not over an interactive control (a button, a prompt): there the conventional cursor
## is the right tool.
func _view_allows(cursor: Vector2) -> bool:
	if not get_viewport().get_visible_rect().has_point(cursor):
		return false
	var hovered := get_viewport().gui_get_hovered_control()
	return hovered == null or hovered.mouse_filter != Control.MOUSE_FILTER_STOP or not hovered.is_visible_in_tree()


## A scripted run (visual scenarios, determinism) must not touch the real OS cursor.
static func deterministic_run() -> bool:
	return CardAim.deterministic_input


## The pixels of the cross (white ink), relative to the hotspot: the centre pixel is centred exactly on it.
static func ink_rects() -> Array[Rect2]:
	var near := 0.5 + GAP  # the arms start half a pixel (the centre pixel) plus the gap away from the hotspot
	var far := near + ARM
	return [
		Rect2(-0.5, -0.5, 1, 1),
		Rect2(near, -0.5, ARM, 1),
		Rect2(-far, -0.5, ARM, 1),
		Rect2(-0.5, near, 1, ARM),
		Rect2(-0.5, -far, 1, ARM),
	]


## Pixel-art cross: dark outline first, then the white pixels, so the outline never covers the ink.
class _CrosshairArt:
	extends Node2D

	func _draw() -> void:
		var rects := AimCrosshair.ink_rects()
		for r in rects:
			draw_rect(r.grow(1.0), OUTLINE)
		for r in rects:
			draw_rect(r, INK)
