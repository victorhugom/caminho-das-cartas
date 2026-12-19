class_name TouchControls
extends CanvasLayer
## Twin-stick on-screen controls (RC3). Owns a TouchAimRouter (multitouch rules) and a TouchCombat (the bridge to the
## shared Player), reads raw screen touches by finger index (no GUI node, no emulated mouse) and draws the two sticks
## and the round buttons. The hand itself is the approved fan HUD of the AbilityHud; tapping a card only SELECTS it.
##
##   left stick   movement, 360 degrees          right stick   aim, 360 degrees; held past the dead zone = basic fire
##   ACTION       the selected card's ability     ULTIMATE      the Ultimate (key Q)     DODGE / INTERACT / INVENTORY
##
## Created by the AbilityHud on touch devices only (or with OMDC_TOUCH=1 for desktop tests); the desktop controls are
## untouched. Every button sends the SAME input action the keyboard uses (or calls the shared Player entry point), so PC
## and Android share one rule path. Each finger belongs to exactly one control from press to release.

static var force_enabled := false

var player: Player
var hud: AbilityHud
var router := TouchAimRouter.new()
var combat: TouchCombat
var layout := {}
## the player's own arrangement (position, size, opacity, dead zones); the factory layout when nothing was saved
var prefs: TouchLayoutPrefs = TouchLayoutPrefs.current()

var _canvas: Control
var _indicator: TouchAimIndicator
var _button_fingers := {}  # finger -> button key
var _pressed := {}  # button key -> true while held
var _stick_origin := {"move": Vector2.ZERO, "aim": Vector2.ZERO}
var _stick_vector := {"move": Vector2.ZERO, "aim": Vector2.ZERO}
var _insets := Vector4.ZERO

## "on": when the button acts (press = immediately, release = a tap that stays on the button)
const BUTTONS := {
	"inventory": {"label": "", "action": "ui_draw_cards", "icon": "tarot_fan", "on": "release"},
	"dodge": {"label": "Esquiva", "action": "ui_dash", "on": "press"},
	"interact": {"label": "Agir", "action": "ui_interact", "on": "release"},
	"ultimate": {"label": "", "action": "ui_special_attack", "on": "press"},
	"action": {"label": "", "action": "", "on": "press"},
}


static func wanted() -> bool:
	return force_enabled or MenuSettings.is_mobile() or OS.get_environment("OMDC_TOUCH") == "1"


func _ready() -> void:
	layer = 3
	combat = TouchCombat.new(player)
	router.moved.connect(_on_moved)
	router.aimed.connect(_on_aimed)
	router.card_selected.connect(_on_card_selected)
	router.aim_released.connect(_on_aim_released)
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
		player.add_child(_indicator)
	var window := get_tree().root
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND  # wider / taller phones show more, never bars
	window.size_changed.connect(relayout)
	relayout()


## The controls leave the tree with the Player (Ultimate transformation, scene change): nothing may stay pressed.
func _exit_tree() -> void:
	if Player.reparenting:
		return  # only moving to another island of the open world: the finger is still on the stick
	if combat != null:
		cancel_everything()


## Recomputes every rectangle from the real viewport and safe area (called on resize / rotation).
func relayout() -> void:
	var view := get_viewport().get_visible_rect().size
	var safe := Rect2i()
	var screen := Vector2i.ZERO
	if DisplayServer.get_name() != "headless":
		safe = DisplayServer.get_display_safe_area()
		screen = DisplayServer.screen_get_size()
	_insets = TouchLayout.insets(safe, screen, view)
	layout = TouchLayout.compute(view, _insets, prefs)
	_apply_overlay_prefs()
	if hud != null:
		hud.apply_touch_layout(layout, _insets)
	_canvas.queue_redraw()


## Applies new preferences (the editor saved, or restored the default) and lays everything out again.
func apply_prefs(new_prefs: TouchLayoutPrefs) -> void:
	prefs = new_prefs
	relayout()


func _apply_overlay_prefs() -> void:
	router.move_dead_zone = prefs.move_dead_zone
	router.aim_dead_zone = prefs.aim_dead_zone
	if _canvas != null:
		_canvas.modulate.a = prefs.opacity


func _notification(what: int) -> void:
	var lost := what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT
	if lost or what == NOTIFICATION_APPLICATION_PAUSED:
		cancel_everything()


## Focus lost / menu / pause / dying: every finger is dropped, no shot leaves, the sticks stop, nothing is half used.
func cancel_everything() -> void:
	router.cancel_all()
	combat.cancel()
	_button_fingers.clear()
	_pressed.clear()
	_stick_vector = {"move": Vector2.ZERO, "aim": Vector2.ZERO}


func blocked() -> bool:
	return player == null or player.is_dying or get_tree().paused or player.is_menu_open() or player.is_dialog_active()


func _process(delta: float) -> void:
	var off := blocked()
	_canvas.visible = not off
	if off and (router.active_fingers() > 0 or not _button_fingers.is_empty() or combat.aim_active):
		cancel_everything()
	if off:
		return
	combat.update(delta)
	combat.sync_selection()
	if hud != null:
		hud.touch_selected_slot = combat.selected_slot
	_canvas.queue_redraw()


func _physics_process(delta: float) -> void:
	if not blocked():
		combat.fire_tick(delta)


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
		_lift_button(finger, false, touch.position)
		return
	if touch.pressed:
		if _press(finger, touch.position):
			get_viewport().set_input_as_handled()
		return
	if _button_fingers.has(finger):
		_lift_button(finger, true, touch.position)
		get_viewport().set_input_as_handled()
	elif router.finger_known(finger):
		router.release(finger)
		get_viewport().set_input_as_handled()


## Where a new finger goes: buttons first, then the hand (a tap selects), then the two stick zones. A finger already
## captured, or a control already held by another finger, is never taken over.
func _press(finger: int, at: Vector2) -> bool:
	if router.finger_known(finger) or _button_fingers.has(finger):
		return false
	for key: String in BUTTONS:
		if button_visible(key) and (button_rect(key) as Rect2).grow(10.0).has_point(at) and not _is_held(key):
			_button_fingers[finger] = key
			_pressed[key] = true
			if BUTTONS[key]["on"] == "press":
				trigger(key)
			return true
	if hud != null:
		var slot := hud.card_at(at)
		if slot >= 0:
			return router.press(finger, slot, at, 1.0)
	if (layout["move_zone"] as Rect2).has_point(at):
		_stick_origin["move"] = at
		return router.press(finger, TouchAimRouter.Pad.MOVE, at, float(layout["move_radius"]))
	if (layout["aim_zone"] as Rect2).has_point(at):
		_stick_origin["aim"] = at
		return router.press(finger, TouchAimRouter.Pad.AIM, at, float(layout["aim_radius"]))
	return false


func _is_held(key: String) -> bool:
	return _button_fingers.values().has(key)


func _lift_button(finger: int, released: bool, at: Vector2) -> void:
	if not _button_fingers.has(finger):
		return
	var key: String = _button_fingers[finger]
	_button_fingers.erase(finger)
	_pressed.erase(key)
	if key == "action":
		combat.release_action()
	elif released and BUTTONS[key]["on"] == "release":
		if (button_rect(key) as Rect2).grow(10.0).has_point(at) and button_visible(key):
			trigger(key)


func button_rect(key: String) -> Rect2:
	return layout[key]


## Whether a button is on screen now: "Agir" only while something can be interacted; the action button only while the
## selected card has an ability of its own; the Ultimate whenever the run has it (dim while locked / charging).
func button_visible(key: String) -> bool:
	if key == "interact":
		return InteractionCall != null and InteractionCall.canvas_layer != null and InteractionCall.canvas_layer.visible
	if key == "action":
		return combat.action_available()
	if key == "ultimate":
		return player != null and player.run != null
	return true


## Fires a button. The action button asks the Player's own pipeline; the others send the keyboard's own action (the
## Player cannot tell a tap from a key: one rule path for PC and Android).
func trigger(key: String) -> void:
	if key == "action":
		combat.use_action()
		return
	var action: String = BUTTONS[key]["action"]
	var down := InputEventAction.new()
	down.action = action
	down.pressed = true
	Input.parse_input_event(down)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)


## Scenario / test hooks: a SIMULATED finger (phase 0 = press, 1 = drag, 2 = release) at viewport point `at`; the same
## ScreenTouch / ScreenDrag events a real finger would produce.
func debug_touch(finger: int, at: Vector2, phase: int) -> void:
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


## Same, relative to the centre of the movement / aim stick home, or of a button.
func debug_move_touch(dx: float, dy: float, phase: int, finger := 8) -> void:
	debug_touch(finger, (layout["move_home"] as Vector2) + Vector2(dx, dy), phase)


func debug_aim_touch(dx: float, dy: float, phase: int, finger := 9) -> void:
	debug_touch(finger, (layout["aim_home"] as Vector2) + Vector2(dx, dy), phase)


func debug_button_touch(key: String, phase: int, finger := 10) -> void:
	debug_touch(finger, (layout[key] as Rect2).get_center(), phase)


func debug_card_touch(slot: int, phase: int, finger := 7) -> void:
	debug_touch(finger, hud.card_point(slot), phase)


func _on_moved(vector: Vector2) -> void:
	_stick_vector["move"] = vector
	combat.set_move(vector)


func _on_aimed(direction: Vector2, strength: float, active: bool) -> void:
	_stick_vector["aim"] = direction * strength if active else Vector2.ZERO
	combat.set_aim(direction, strength, active)


func _on_aim_released(direction: Vector2, _strength: float) -> void:
	if not blocked():
		combat.fire_released(direction)


func _on_card_selected(slot: int) -> void:
	combat.select(slot)


## The sticks and the round buttons, drawn in code (UiTokens palette, no new art): ink disc, gold ring, pixel label.
class _Canvas:
	extends Control

	var controls: TouchControls

	func _draw() -> void:
		if controls == null or controls.layout.is_empty():
			return
		_draw_stick("move", TouchAimRouter.Pad.MOVE, controls.layout["move_home"], controls.layout["move_radius"])
		_draw_stick("aim", TouchAimRouter.Pad.AIM, controls.layout["aim_home"], controls.layout["aim_radius"])
		for key: String in TouchControls.BUTTONS:
			if controls.button_visible(key):
				_draw_button(key)

	func _draw_stick(stick: String, pad: int, home: Vector2, radius: float) -> void:
		var live := controls.router.is_held(pad)
		var base: Vector2 = controls._stick_origin[stick] if live else home
		var alpha := 0.55 if live else 0.28
		draw_circle(base, radius, Color(UiTokens.INK, alpha * 0.7))
		draw_arc(base, radius, 0.0, TAU, 40, Color(UiTokens.LINE, alpha + 0.2), 2.0)
		var knob: Vector2 = base + (controls._stick_vector[stick] as Vector2) * radius
		var armed: bool = stick == "aim" and controls.combat.aim_active  # letting go now would fire
		if stick == "aim":  # the cancel zone: let go inside it and nothing leaves
			draw_arc(base, radius * TouchAimRouter.AIM_DEAD_ZONE, 0.0, TAU, 24, Color(UiTokens.LINE, alpha + 0.1), 1.5)
		var tint := UiTokens.DANGER if armed else UiTokens.GOLD
		draw_circle(knob, 26.0, Color(tint, alpha + 0.2))
		draw_arc(knob, 26.0, 0.0, TAU, 24, Color(UiTokens.OUTLINE, 0.8), 2.0)

	func _draw_button(key: String) -> void:
		var font := UiTokens.font()
		var rect := controls.button_rect(key)
		var held: bool = controls._pressed.has(key)
		var c := rect.get_center()
		var r := rect.size.x * 0.5
		var dim := 1.0
		var ring: Color = UiTokens.GOLD if held else UiTokens.LINE
		var label: String = TouchControls.BUTTONS[key]["label"]
		if key == "action":
			var def := controls.combat.selected_def()
			label = def.label() if def != null else ""
			ring = CombatFx.element_color(def.element) if def != null else ring
		elif key == "ultimate":
			var state := controls.player.run.ultimate
			label = "Q" if state.is_ready() else ""
			dim = 1.0 if state.is_ready() else 0.55
			if state.is_unlocked:
				draw_arc(c, r + 5.0, -PI * 0.5, -PI * 0.5 + TAU * state.fraction(), 32, UiTokens.GOLD, 3.0)
		draw_circle(c, r, Color(UiTokens.INK, (0.9 if held else 0.62) * dim))
		draw_arc(c, r, 0.0, TAU, 32, Color(ring, dim), 2.0)
		if TouchControls.BUTTONS[key].has("icon"):
			InventoryIcon.draw_fan(self, c + Vector2(0, -1), 1.15, 1.0)
			return
		if key == "ultimate" and not controls.player.run.ultimate.is_unlocked:
			var lock := AbilityHud.ULT_LOCK_TEX
			draw_texture_rect(lock, Rect2(c - Vector2(14, 14), Vector2(28, 28)), false, Color(1, 1, 1, 0.8))
			return
		var size := 12 if label.length() > 5 else 14
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, size).x
		draw_string(
			font, c + Vector2(-w * 0.5, size * 0.35), label, HORIZONTAL_ALIGNMENT_LEFT, -1, size, UiTokens.PAPER
		)
