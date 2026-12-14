class_name CardWidget
extends Control
## THE card face of the game UI (Sprint 07): the approved V03 modular card, 88x132 at 1:1. HUD hand, tarot ritual, deck
## screen and replace grid build this one component; everything shown comes from an AbilityDef (built from the card's
## CardDefinition), so a new card needs no UI code.
##
## Layers (inside `body`): base, art (76x76), cooldown shade, rarity frame, name, cost (mana icon + integer), right-hand
## tag (uses "xN" or missing mana "-N"), cooldown hourglass + seconds, overlay (cost box, X, selection brackets, key).
## States are independent properties and every one changes a SHAPE, not just a colour:
##   selected   -> gold corner brackets (+ the HUD lifts the card)
##   cooldown   -> hourglass + seconds on the art, the art is revealed from the bottom up
##   no mana    -> empty orb, cost in a red box, "-N" = how many units are missing
##   exhausted  -> X over the art and "x0"
##
## `body` carries the visual offsets (lift, hover, shake), so a container can lay out the root at a fixed size.

const SIZE := UiTokens.CARD
const SELECT_OVERLAY := preload("res://assets/gui/hud_leque_v01/cartas/selecao_overlay_96x140.png")
const HOVER_OVERLAY := preload("res://assets/gui/hud_leque_v01/cartas/hover_overlay_96x140.png")
const HOVER_LIFT := 6.0

var def: AbilityDef
var selected := false
var preparing := false  # gold brackets in the "danger" tone: the card is being prepared (aim mode)
## fan HUD: the 96x140 selection / hover overlays replace the corner brackets, and the charge pips are left to the
## single AmmoRow (one indicator, never one per card)
var fan_overlay := false
var show_charge_pips := true
var hovered := false:
	set(value):
		if value != hovered:
			hovered = value
			_overlay.queue_redraw()
var key_text := ""  # hand position tag above the card ("1".."3"); "" = none
var cooldown_left := 0.0
var cooldown_fraction := 0.0  # 0 = ready .. 1 = just used
var missing := 0  # mana units the player still lacks (0 = can pay)
var uses_left := -1  # -1 = no per-card limit: nothing is shown
## prepaid charges (Android playtest V0.1): drawn as small lights on the frame when the card grants more than one
var charges_left := 0
var charges_total := 1
var cost_text_override := "":  # e.g. "poder" for cards that cost no mana
	set(value):
		if value != cost_text_override:
			cost_text_override = value
			_refresh()
var body: Control
var last_font_size := UiTokens.FONT_BODY

var _art: TextureRect
var _legacy_icon: TextureRect
var _shade: ColorRect
var _edge: ColorRect
var _frame: TextureRect
var _name: Label
var _cost_icon: TextureRect
var _cost: Label
var _tag: Label
var _hourglass: TextureRect
var _seconds: Label
var _flash: ColorRect
var _overlay: Overlay
var _tween: Tween


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	pivot_offset = SIZE / 2.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	body = Control.new()
	body.name = "Body"
	body.size = SIZE
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(body)
	var base := _texture_rect("Base", UiTokens.face_base(), Vector2.ZERO, SIZE)
	_art = _texture_rect("Art", null, UiTokens.ART_RECT.position, UiTokens.ART_RECT.size)
	_legacy_icon = _texture_rect("LegacyIcon", null, Vector2(24, 43), Vector2(40, 40))
	_legacy_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_shade = ColorRect.new()
	_shade.name = "Shade"
	_shade.color = UiTokens.SHADE
	_shade.position = UiTokens.ART_RECT.position
	_shade.size = Vector2(UiTokens.ART_RECT.size.x, 0)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge = ColorRect.new()
	_edge.name = "ShadeEdge"
	_edge.color = UiTokens.PAPER
	_edge.size = Vector2(UiTokens.ART_RECT.size.x, 2)
	_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame = _texture_rect("Frame", null, Vector2.ZERO, SIZE)
	_name = _label("Name", Vector2(4, 4), Vector2(80, 20), HORIZONTAL_ALIGNMENT_CENTER)
	_cost_icon = _texture_rect("CostIcon", UiTokens.icon("mana", 16), Vector2(9, 108), Vector2(16, 16))
	_cost = _label("Cost", Vector2(28, 107), Vector2(24, 18), HORIZONTAL_ALIGNMENT_LEFT)
	_tag = _label("Tag", Vector2(44, 107), Vector2(38, 18), HORIZONTAL_ALIGNMENT_RIGHT)
	_hourglass = _texture_rect("Hourglass", UiTokens.icon("recarga", 16), Vector2(64, 108), Vector2(16, 16))
	_hourglass.visible = false
	_seconds = _label("Seconds", UiTokens.ART_RECT.position, UiTokens.ART_RECT.size, HORIZONTAL_ALIGNMENT_CENTER)
	_seconds.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_seconds.add_theme_font_size_override("font_size", UiTokens.FONT_TITLE)
	_seconds.add_theme_constant_override("outline_size", 5)
	_seconds.visible = false
	_flash = ColorRect.new()
	_flash.name = "Flash"
	_flash.color = Color(UiTokens.GOLD, 0.0)
	_flash.size = SIZE
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay = Overlay.new()
	_overlay.name = "Overlay"
	_overlay.card = self
	_overlay.size = SIZE
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for n: Control in [
		base,
		_art,
		_legacy_icon,
		_shade,
		_edge,
		_frame,
		_name,
		_cost_icon,
		_cost,
		_tag,
		_hourglass,
		_seconds,
		_flash,
		_overlay
	]:
		body.add_child(n)


## Builds the card of `new_def`. null = an empty frame (nothing shown but the base).
func bind(new_def: AbilityDef) -> void:
	def = new_def
	if def == null:
		_art.texture = null
		_legacy_icon.texture = null
		_frame.texture = UiTokens.face_frame(0)
		_name.text = ""
		_cost.text = ""
		_cost_icon.visible = false
		_refresh()
		return
	if def.face_art != null:
		_art.texture = def.face_art
		_legacy_icon.texture = null
	else:  # a card without V03 art still reads right: its legacy face scaled into the frame
		_art.texture = def.card_art
		_legacy_icon.texture = def.card_icon
	_frame.texture = UiTokens.face_frame(def.rarity)
	_fit_name(def.label())
	_refresh()


## State in one call (the HUD calls it every frame; it only redraws when something changed).
func set_state(
	new_cooldown_left: float, new_fraction: float, new_missing: int, new_uses_left := -1, new_selected := false
) -> void:
	var changed := (
		not is_equal_approx(new_cooldown_left, cooldown_left)
		or not is_equal_approx(new_fraction, cooldown_fraction)
		or new_missing != missing
		or new_uses_left != uses_left
		or new_selected != selected
	)
	cooldown_left = new_cooldown_left
	cooldown_fraction = new_fraction
	missing = new_missing
	uses_left = new_uses_left
	selected = new_selected
	if changed:
		_refresh()


## Prepaid charges of this card unit out of what one payment grants (pips are shown only for total > 1).
func set_charges(left: int, total: int) -> void:
	if left != charges_left or total != charges_total:
		charges_left = left
		charges_total = total
		_overlay.queue_redraw()


func set_selected(on: bool) -> void:
	if selected != on:
		selected = on
		_refresh()


func set_key_text(text: String) -> void:
	key_text = text
	_overlay.queue_redraw()


## "exhausted" > "cooldown" > "no_mana" > "ready": the state the card is shown in.
func state_name() -> String:
	if uses_left == 0:
		return "exhausted"
	if cooldown_left > 0.0:
		return "cooldown"
	if missing > 0:
		return "no_mana"
	return "ready"


func is_available() -> bool:
	return state_name() == "ready"


## Text probes (tests read what the player reads).
func name_text() -> String:
	return _name.text


func cost_text() -> String:
	return _cost.text


func tag_text() -> String:
	return _tag.text


func seconds_text() -> String:
	return _seconds.text if _seconds.visible else ""


func art_texture() -> Texture2D:
	return _art.texture


func frame_texture() -> Texture2D:
	return _frame.texture


## Raises or lowers the card (selected card / mouse hover); a short tween, instant with reduced motion.
func lift_to(offset_y: float) -> void:
	_kill_tween()
	var seconds := UiTokens.dur(UiTokens.T_FAST)
	if seconds <= 0.0:
		body.position.y = offset_y
		return
	_tween = create_tween()
	_tween.tween_property(body, "position:y", offset_y, seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The card is ready again: a short gold pulse over the face.
func pulse_ready() -> void:
	_pulse(UiTokens.GOLD, 0.45)


## The cast was refused (no mana): a 3-frame shake and a red pulse.
func deny() -> void:
	_pulse(UiTokens.DANGER, 0.4)
	if not UiTokens.motion_on():
		return
	var origin := body.position.x
	var tween := create_tween()
	for dx: float in [4.0, -4.0, 2.0, 0.0]:
		tween.tween_property(body, "position:x", origin + dx, UiTokens.T_SHAKE)


func _pulse(color: Color, strength: float) -> void:
	if not UiTokens.motion_on():
		return
	_flash.color = Color(color, strength)
	var tween := create_tween()
	tween.tween_property(_flash, "color:a", 0.0, UiTokens.T_MED + 0.1)


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()


func _refresh() -> void:
	var cooling := cooldown_left > 0.0 and def != null
	_shade.visible = cooling or uses_left == 0
	_edge.visible = cooling and cooldown_fraction > 0.0 and cooldown_fraction < 1.0
	if cooling:
		_shade.size.y = UiTokens.ART_RECT.size.y * clampf(cooldown_fraction, 0.0, 1.0)
		_edge.position = Vector2(UiTokens.ART_RECT.position.x, UiTokens.ART_RECT.position.y + _shade.size.y)
	elif uses_left == 0:
		_shade.size.y = UiTokens.ART_RECT.size.y
	_hourglass.visible = cooling and cost_text_override == ""
	_seconds.visible = cooling and cost_text_override == ""
	if cooling:
		_seconds.text = "%d" % ceili(cooldown_left) if cooldown_left >= 10.0 else "%.1f" % cooldown_left
	var short := missing > 0
	var dark := Color(0.62, 0.62, 0.66) if short else Color.WHITE
	if uses_left == 0:
		dark = Color(0.4, 0.4, 0.44)
	_art.modulate = dark
	_legacy_icon.modulate = dark
	_cost_icon.modulate = Color(0.3, 0.3, 0.34) if short else Color.WHITE  # an empty orb
	if def != null:
		_cost_icon.visible = cost_text_override == "" and def.kind != AbilityDef.Kind.UNLOCK
		var text := cost_text_override
		if text == "":
			text = "poder" if def.kind == AbilityDef.Kind.UNLOCK else str(roundi(def.mana_cost))
		_cost.text = text
		_cost.position.x = 28.0 if _cost_icon.visible else 9.0
		_cost.size.x = 24.0 if _cost_icon.visible else 60.0
	_cost.add_theme_color_override("font_color", UiTokens.DANGER if short else UiTokens.PAPER)
	_tag.add_theme_color_override("font_color", UiTokens.DANGER if (short and uses_left != 0) else UiTokens.PAPER)
	if uses_left >= 0:
		_tag.text = "x%d" % uses_left
	elif short:
		_tag.text = "-%d" % missing  # the units still missing
	else:
		_tag.text = ""
	_tag.visible = _tag.text != "" and not (cooling and uses_left < 0 and not short)
	_overlay.queue_redraw()


## Shrinks the label until it fits the title strip (never wraps, never clips).
func _fit_name(text: String) -> void:
	_name.text = text
	var font := UiTokens.font()
	last_font_size = UiTokens.FONT_BODY
	for size_try: int in [16, 14, 12, 10, 8]:
		last_font_size = size_try
		if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_try).x <= 76.0:
			break
	_name.add_theme_font_size_override("font_size", last_font_size)


func _texture_rect(node_name: String, texture: Texture2D, at: Vector2, extent: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.name = node_name
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.position = at
	rect.size = extent
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _label(node_name: String, at: Vector2, extent: Vector2, align: HorizontalAlignment) -> Label:
	var label := UiTokens.label("")
	label.name = node_name
	label.position = at
	label.size = extent
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", UiTokens.font())
	label.add_theme_constant_override("outline_size", 3)
	label.add_theme_color_override("font_outline_color", UiTokens.OUTLINE)
	label.clip_text = true
	return label


## The shapes that are not textures: the red box around a cost nobody can pay, the exhausted X, the selection brackets
## and the key tag above the card. Drawn on one Control so they sit above everything else.
class Overlay:
	extends Control

	var card: CardWidget

	## Charge lights along the bottom of the art, inside the frame: lit = a prepaid use is left, dark = spent. Shape and
	## brightness both change, so the state never depends on colour alone.
	func _draw_charges() -> void:
		var total := card.charges_total
		if total <= 1 or total > 8 or not card.show_charge_pips:
			return
		var gap := 11.0
		var x0 := 44.0 - gap * (total - 1) / 2.0
		for i in total:
			var at := Vector2(x0 + gap * i, 96.0)
			if i < card.charges_left:
				draw_circle(at, 4.5, Color(UiTokens.GOLD, 0.35))
				draw_circle(at, 3.0, UiTokens.GOLD)
			else:
				draw_circle(at, 3.0, UiTokens.OUTLINE)
				draw_arc(at, 3.0, 0.0, TAU, 12, UiTokens.MUTED, 1.0)

	func _draw() -> void:
		if card == null or card.def == null:
			return
		_draw_charges()
		if card.missing > 0 and card.uses_left != 0:
			draw_rect(Rect2(6, 105, 44, 22), UiTokens.DANGER, false, 2.0)
		if card.uses_left == 0:
			var c := Vector2(44, 63)
			for sign_x: float in [-1.0, 1.0]:
				draw_line(c + Vector2(-16 * sign_x, -16), c + Vector2(16 * sign_x, 16), UiTokens.OUTLINE, 9.0)
			for sign_x: float in [-1.0, 1.0]:
				draw_line(c + Vector2(-16 * sign_x, -16), c + Vector2(16 * sign_x, 16), UiTokens.PAPER, 5.0)
		if card.fan_overlay and card.hovered and not card.selected and not card.preparing:
			draw_texture(HOVER_OVERLAY, Vector2(-4, -4))
		if card.fan_overlay and card.selected and not card.preparing:
			draw_texture(SELECT_OVERLAY, Vector2(-4, -4))
		elif card.selected or card.preparing:
			var color := UiTokens.DANGER.lightened(0.3) if card.preparing else UiTokens.GOLD
			var arm := 12.0
			for corner: Vector2 in [Vector2(-4, -4), Vector2(92, -4), Vector2(-4, 136), Vector2(92, 136)]:
				var sx := 1.0 if corner.x < 44 else -1.0
				var sy := 1.0 if corner.y < 66 else -1.0
				draw_line(corner + Vector2(-sx * 1.5, 0), corner + Vector2(sx * arm, 0), color, 3.0)
				draw_line(corner + Vector2(0, -sy * 1.5), corner + Vector2(0, sy * arm), color, 3.0)
		if card.key_text != "":
			draw_rect(Rect2(38, -16, 13, 14), UiTokens.PAPER)
			draw_rect(Rect2(38, -16, 13, 14), UiTokens.OUTLINE, false, 1.0)
			draw_string(
				UiTokens.font(), Vector2(38, -4), card.key_text, HORIZONTAL_ALIGNMENT_CENTER, 13.0, 16, UiTokens.INK
			)
