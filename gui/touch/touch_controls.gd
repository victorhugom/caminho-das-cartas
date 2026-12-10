class_name TouchControls
extends CanvasLayer
## Android playtest V0.1, stages B + C: the on-screen controls. Owns a TouchAimRouter (multitouch rules) and a
## TouchCombat (the bridge to the shared Player), reads raw screen touches by finger index (no GUI node, no emulated
## mouse) and draws the stick and the round buttons. The hand itself is the AbilityHud: each of its three cards is
## also the aim control of that card.
##
## Created by the AbilityHud on touch devices only (or with OMDC_TOUCH=1 for desktop tests); the desktop controls are
## untouched. Every action (pause, table, dodge, ultimate, interact) goes through the SAME input actions the keyboard
## uses, so PC and Android share one rule path. All finger rules live in TouchAimRouter.

static var force_enabled := false

var player: Player
var hud: AbilityHud
var router := TouchAimRouter.new()
var combat: TouchCombat
var layout := {}

var _canvas: Control
var _indicator: TouchAimIndicator
var _button_fingers := {}  # finger -> button key
var _pressed := {}  # button key -> true while held
var _stick_origin := Vector2.ZERO
var _stick_vector := Vector2.ZERO
var _stick_active := false
var _insets := Vector4.ZERO

const BUTTONS := {
	"inventory": {"label": "", "action": "ui_draw_cards", "icon": "tarot_fan"},  # opens the inventory = the real pause
	"dodge": {"label": "Esquiva", "action": "ui_dash"},
	"interact": {"label": "Agir", "action": "ui_interact"},
	"ultimate": {"label": "", "action": "ui_special_attack"},
}


static func wanted() -> bool:
	return force_enabled or MenuSettings.is_mobile() or OS.get_environment("OMDC_TOUCH") == "1"


func _ready() -> void:
	layer = 3
	combat = TouchCombat.new(player)
	router.prepared.connect(_on_prepared)
	router.aimed.connect(_on_aimed)
	router.fired.connect(_on_fired)
	router.cancelled.connect(_on_cancelled)
	router.moved.connect(_on_moved)
	_canvas = _Canvas.new()
	_canvas.name = "Canvas"
	(_canvas as _Canvas).controls = self
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_canvas)
	if player != null:
		_indicator = TouchAimIndicator.new()
		_indicator.name = "TouchAimIndicator"
		_indicator.combat = combat
		_indicator.router = router
		player.add_child(_indicator)
	var window := get_tree().root
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND  # wider / taller phones show more, never bars
	window.size_changed.connect(relayout)
	relayout()


func _exit_tree() -> void:
	if player != null and is_instance_valid(player):
		player.touch_move = Vector2.ZERO


## Recomputes every rectangle from the real viewport and safe area (called on resize / rotation).
func relayout() -> void:
	var view := get_viewport().get_visible_rect().size
	var safe := Rect2i()
	var screen := Vector2i.ZERO
	if DisplayServer.get_name() != "headless":
		safe = DisplayServer.get_display_safe_area()
		screen = DisplayServer.screen_get_size()
	_insets = TouchLayout.insets(safe, screen, view)
	layout = TouchLayout.compute(view, _insets)
	if hud != null:
		hud.apply_touch_layout(layout, _insets)
	_canvas.queue_redraw()


func _notification(what: int) -> void:
	var lost := what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT
	if lost or what == NOTIFICATION_APPLICATION_PAUSED:
		cancel_everything()


## Focus lost / menu / pause / dying: every finger is dropped, no shot leaves, the stick stops.
func cancel_everything() -> void:
	router.cancel_all()
	combat.cancel()
	combat.set_move(Vector2.ZERO)
	_button_fingers.clear()
	_pressed.clear()
	_stick_active = false
	_stick_vector = Vector2.ZERO
	if hud != null:
		hud.touch_aim_slot = -1


func blocked() -> bool:
	return player == null or player.is_dying or get_tree().paused or player.is_menu_open() or player.is_dialog_active()


func _process(_delta: float) -> void:
	var off := blocked()
	_canvas.visible = not off
	if off and (router.active_fingers() > 0 or not _button_fingers.is_empty() or combat.is_preparing()):
		cancel_everything()
	if not off:
		_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	if layout.is_empty():
		return
	if event is InputEventScreenTouch:
		_on_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if _button_fingers.has(drag.index):
			get_viewport().set_input_as_handled()
		elif router.finger_known(drag.index):
			router.drag(drag.index, drag.position)
			get_viewport().set_input_as_handled()


func _on_touch(touch: InputEventScreenTouch) -> void:
	if blocked():
		cancel_everything()
		return
	var finger := touch.index
	if touch.canceled:
		router.touch_cancelled(finger)
		_button_fingers.erase(finger)
		return
	if touch.pressed:
		if _press(finger, touch.position):
			get_viewport().set_input_as_handled()
		return
	if _button_fingers.has(finger):
		var key: String = _button_fingers[finger]
		_button_fingers.erase(finger)
		_pressed.erase(key)
		if (button_rect(key) as Rect2).grow(10.0).has_point(touch.position) and button_visible(key):
			trigger(key)
		get_viewport().set_input_as_handled()
	elif router.finger_known(finger):
		router.release(finger)
		get_viewport().set_input_as_handled()


func _press(finger: int, at: Vector2) -> bool:
	var cards: Array = layout["cards"]
	for i in cards.size():
		if (cards[i] as Rect2).grow(8.0).has_point(at):
			var origin := (cards[i] as Rect2).get_center()
			return router.press(finger, i, origin, TouchLayout.AIM_RADIUS)
	for key: String in BUTTONS:
		if button_visible(key) and (button_rect(key) as Rect2).grow(10.0).has_point(at):
			_button_fingers[finger] = key
			_pressed[key] = true
			return true
	if (layout["stick_zone"] as Rect2).has_point(at):
		_stick_origin = at
		return router.press(finger, TouchAimRouter.Pad.MOVE, at, TouchLayout.STICK_RADIUS)
	return false


func button_rect(key: String) -> Rect2:
	return layout[key]


## Whether a button is on screen now: the ultimate only once unlocked, "Agir" only while something can be interacted.
func button_visible(key: String) -> bool:
	if key == "ultimate":
		return hud != null and hud.ultimate_card != null and hud.ultimate_card.visible
	if key == "interact":
		return InteractionCall != null and InteractionCall.canvas_layer != null and InteractionCall.canvas_layer.visible
	return true


## Sends the keyboard's own action: the Player cannot tell a tap from a key (one rule path for PC and Android).
func trigger(key: String) -> void:
	var action: String = BUTTONS[key]["action"]
	var down := InputEventAction.new()
	down.action = action
	down.pressed = true
	Input.parse_input_event(down)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)


## Scenario / test hooks: a SIMULATED finger (phase 0 = press, 1 = drag, 2 = release) on hand card `slot`, `dx, dy`
## viewport units from its centre; the same ScreenTouch / ScreenDrag events a real finger would produce.
func debug_card_touch(slot: int, dx: float, dy: float, phase: int, finger := 7) -> void:
	_debug_event(finger, (layout["cards"][slot] as Rect2).get_center() + Vector2(dx, dy), phase)


## Same for the movement stick: `dx, dy` from the centre of the stick zone.
func debug_stick_touch(dx: float, dy: float, phase: int, finger := 8) -> void:
	_debug_event(finger, (layout["stick_zone"] as Rect2).get_center() + Vector2(dx, dy), phase)


func _debug_event(finger: int, at: Vector2, phase: int) -> void:
	if phase == 1:
		var drag := InputEventScreenDrag.new()
		drag.index = finger
		drag.position = at
		_input(drag)
		return
	var touch := InputEventScreenTouch.new()
	touch.index = finger
	touch.position = at
	touch.pressed = phase == 0
	_input(touch)


func _on_prepared(pad: int) -> void:
	combat.begin(pad)
	_sync_hud()


func _on_aimed(pad: int, direction: Vector2, strength: float) -> void:
	combat.aim(pad, direction, strength)


func _on_fired(pad: int, direction: Vector2) -> void:
	combat.release_fire(pad, direction, router.last_release_strength)
	_sync_hud()


func _on_cancelled(pad: int) -> void:
	combat.release_neutral(pad)
	_sync_hud()


func _on_moved(vector: Vector2) -> void:
	_stick_vector = vector
	_stick_active = router.is_preparing(TouchAimRouter.Pad.MOVE)
	combat.set_move(vector)


func _sync_hud() -> void:
	if hud != null:
		hud.touch_aim_slot = combat.prepared_slot()


## The round buttons and the stick, drawn in code (UiTokens palette, no new art): ink disc, gold ring, pixel font label.
class _Canvas:
	extends Control

	var controls: TouchControls

	func _draw() -> void:
		if controls == null or controls.layout.is_empty():
			return
		var font := UiTokens.font()
		for key: String in TouchControls.BUTTONS:
			if key == "ultimate" or not controls.button_visible(key):
				continue
			var rect := controls.button_rect(key)
			var held: bool = controls._pressed.has(key)
			var c := rect.get_center()
			var r := rect.size.x * 0.5
			draw_circle(c, r, Color(UiTokens.INK, 0.9 if held else 0.62))
			draw_arc(c, r, 0.0, TAU, 32, UiTokens.GOLD if held else UiTokens.LINE, 2.0)
			if TouchControls.BUTTONS[key].has("icon"):
				InventoryIcon.draw_fan(self, c + Vector2(0, -1), 1.15, 1.0)
				continue
			var label: String = TouchControls.BUTTONS[key]["label"]
			var size := 12 if label.length() > 5 else 14
			var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, size).x
			draw_string(
				font, c + Vector2(-w * 0.5, size * 0.35), label, HORIZONTAL_ALIGNMENT_LEFT, -1, size, UiTokens.PAPER
			)
		var home: Vector2 = controls.layout["stick_home"]
		var base := controls._stick_origin if controls._stick_active else home
		var alpha := 0.55 if controls._stick_active else 0.28
		draw_circle(base, TouchLayout.STICK_RADIUS, Color(UiTokens.INK, alpha * 0.7))
		draw_arc(base, TouchLayout.STICK_RADIUS, 0.0, TAU, 40, Color(UiTokens.LINE, alpha + 0.2), 2.0)
		var knob := base + controls._stick_vector * TouchLayout.STICK_RADIUS
		draw_circle(knob, 26.0, Color(UiTokens.GOLD, alpha + 0.2))
		draw_arc(knob, 26.0, 0.0, TAU, 24, Color(UiTokens.OUTLINE, 0.8), 2.0)
