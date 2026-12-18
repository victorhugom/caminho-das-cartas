class_name AbilityHud
extends CanvasLayer
## Gameplay HUD "Altar de tarô" (Sprint 07), recomposed as the FAN HUD (V01, approved 2026-12-14): on desktop
## the hand of 3 CardWidgets rests as a fan behind a foreground base, the mana units sit centred under it, ONE
## ammunition row above it (bound to the selected card) and the Ultimate stands apart on the right; the life
## (triangles + portrait) lives in the `Hud` autoload next to it. On touch the SAME fan is used; the cards are selected by tapping them (twin-stick, RC3).
## The inventory badge stays top-right. Nothing else is permanent: no "cards x/12", no "shot: ..." line, no
## control legend (the HUD scene shows those for the first minute only, or while H is held).
##
## Everything shown is read from the player's runtime state and from each card's AbilityDef (= its CardDefinition): a
## new card appears here with no code. Built in code (no scene); every control ignores the mouse so a click on the HUD
## never swallows an attack. The hand states are shapes, not just colours (see CardWidget).

const MANA_POS := Vector2(22, 72)
const HAND_BOTTOM := 12.0
const SLOT_HEIGHT := 148.0  # 16 px of room above the card (key tag) + the card
const CRITICAL_UNITS := 2  # vitality <= this many thirds of a heart = critical

var player: Player

## nodes other code (tests, scenarios) can read
## the mana units (the approved orb art); Sprint 10: the numeric count was removed, only the animated gems remain
var mana_orbs: ManaOrbs
## "Inventário owned/capacity" (the badge, top-right)
var capacity_label: Label
var card_discovery: CardDiscoveryOverlay
## the 3 cards of the hand
var cards: Array[CardWidget] = []
## the empty, reserved area for the future transformation bar
var transformation_slot: Control
## Sprint 10: the Ultimate card (independent from the hand): hidden until unlocked, fills with kills, glows when ready
var ultimate_card: Control
var ultimate_fill: ColorRect
var ultimate_key: Label
var critical := false
## fan HUD (desktop): the hand as a fan, the foreground base, the single ammunition row, the Ultimate frame and lock
var fan: HandFan
var base_center: HudBase
var ammo: AmmoRow
var ultimate_frame: TextureRect
var ultimate_lock: TextureRect
## the approved previews show the Ultimate BEFORE its narrative unlock (darkened + padlock); false = hidden
const SHOW_LOCKED_ULTIMATE := true
const ULT_FRAME_TEX := preload("res://assets/gui/hud_leque_v01/ultimate/moldura_44x64.png")
const ULT_LOCK_TEX := preload("res://assets/gui/hud_leque_v01/ultimate/bloqueada_14x14.png")
var _view := Vector2.ZERO
var _mana_x := INF
## hand position the Android action button will use (the card the player tapped); -1 = none. Shown as the selected card.
var touch_selected_slot := -1
## Android: the SAME fan HUD as the desktop plus the twin-stick TouchControls (cards are selected by tapping them)
var touch_layout := false
var touch_controls: TouchControls
var _slots: Array[Control] = []
var _was_ready: Array[bool] = []
var _was_selected: Array[bool] = []
var _seen_denials := 0
var _health_bound := false
var _last_health := -1
var _vignette: TextureRect
var _critical_tween: Tween


func _ready() -> void:
	layer = 2
	touch_layout = TouchControls.wanted()
	var root := Control.new()
	root.name = "Root"
	root.theme = UiTokens.theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_vignette = _build_vignette()
	root.add_child(_vignette)
	root.add_child(_build_badge())
	root.add_child(_build_hand())
	base_center = HudBase.new()
	base_center.name = "BaseCenter"
	base_center.part = HudBase.Part.CENTER
	root.add_child(base_center)  # in front of the hand: it hides the lower part of the cards
	fan.base = base_center
	fan.pointer_source = _pointer_position
	root.add_child(_build_mana_block())
	ammo = AmmoRow.new()
	ammo.name = "AmmoRow"
	root.add_child(ammo)
	transformation_slot = Control.new()
	transformation_slot.name = "TransformationSlot"
	transformation_slot.custom_minimum_size = Vector2(88, 132)
	transformation_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	transformation_slot.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	transformation_slot.position = Vector2(-112, -144)
	root.add_child(transformation_slot)
	_build_ultimate_card()
	card_discovery = CardDiscoveryOverlay.new()
	card_discovery.name = "CardDiscovery"
	card_discovery.reveal_started.connect(_on_reveal_started)
	add_child(card_discovery)
	if touch_layout:
		touch_controls = TouchControls.new()
		touch_controls.name = "TouchControls"
		touch_controls.player = player
		touch_controls.hud = self
		add_child(touch_controls)


## Android: the hand, mana, ammunition and life keep the approved fan arrangement; only the safe-area inset moves the
## top-left corner. The Ultimate frame is replaced by the round button of the TouchControls (it carries the charge).
func apply_touch_layout(_layout: Dictionary, insets: Vector4) -> void:
	if not touch_layout:
		return
	transformation_slot.visible = false
	var top := Hud.get_node_or_null("CanvasLayer") as CanvasLayer
	if top != null:
		top.offset = Vector2(insets.x, insets.y)


## Hand position (0..2) of the card under `point` (viewport units), -1 = none. Used by the touch controls: the
## VISIBLE part
## of each resting card, with a small margin so a thumb does not have to be exact. The base in front never counts.
func card_at(point: Vector2) -> int:
	if fan == null or player == null or player.is_menu_open() or not visible:
		return -1
	var hit := fan.pick(point)
	if hit >= 0:
		return hit
	if base_center != null and base_center.covers(point):
		return -1
	for i in range(fan.slots.size() - 1, -1, -1):
		var poly := HudGeometry.rest_polygon(i, fan.size)
		var rect := Rect2(poly[0], Vector2.ZERO)
		for corner in poly:
			rect = rect.expand(corner)
		if rect.grow(14.0).has_point(point):
			return i
	return -1


## A point on the visible part of the card of `slot` (tests / scenarios: where a finger would tap it).
func card_point(slot: int) -> Vector2:
	var poly := HudGeometry.rest_polygon(slot, fan.size)
	var rect := Rect2(poly[0], Vector2.ZERO)
	for corner in poly:
		rect = rect.expand(corner)
	return Vector2(rect.get_center().x, rect.position.y + 24.0)


const ULTIMATE_ART := preload("res://assets/enemies/boss/carta_ultimate_composicao.png")


func _build_ultimate_card() -> void:
	ultimate_card = Control.new()
	ultimate_card.name = "UltimateCard"
	ultimate_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ultimate_card.size = Vector2(88, 132)
	ultimate_card.visible = false
	var art := TextureRect.new()
	art.texture = ULTIMATE_ART
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.size = ultimate_card.size
	ultimate_card.add_child(art)
	ultimate_fill = ColorRect.new()  # shrinks from the top as the charge grows: what is still dark is still missing
	ultimate_fill.name = "Charge"
	ultimate_fill.color = Color(0.02, 0.0, 0.08, 0.72)
	ultimate_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ultimate_card.add_child(ultimate_fill)
	ultimate_key = UiTokens.label("Q", UiTokens.FONT_BODY, UiTokens.GOLD)
	ultimate_key.position = Vector2(34, -18)
	ultimate_card.add_child(ultimate_key)
	transformation_slot.add_child(ultimate_card)
	# gold frame (independent of the hand's rarity) and the padlock of the locked state
	ultimate_frame = TextureRect.new()
	ultimate_frame.name = "Frame"
	ultimate_frame.texture = ULT_FRAME_TEX
	ultimate_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ultimate_frame.stretch_mode = TextureRect.STRETCH_SCALE
	ultimate_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ultimate_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	transformation_slot.add_child(ultimate_frame)
	ultimate_lock = TextureRect.new()
	ultimate_lock.name = "Lock"
	ultimate_lock.texture = ULT_LOCK_TEX
	ultimate_lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ultimate_lock.stretch_mode = TextureRect.STRETCH_SCALE
	ultimate_lock.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ultimate_lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ultimate_lock.visible = false
	transformation_slot.add_child(ultimate_lock)


func _refresh_ultimate() -> void:
	var state := player.run.ultimate
	var fan_mode := ultimate_frame != null
	var locked := fan_mode and SHOW_LOCKED_ULTIMATE and not state.is_unlocked
	ultimate_card.visible = (state.is_unlocked or locked) and not player.is_menu_open()
	if fan_mode:
		ultimate_frame.visible = ultimate_card.visible
		ultimate_lock.visible = ultimate_card.visible and locked
	if not ultimate_card.visible:
		return
	var missing := 1.0 - state.fraction()
	ultimate_fill.position = Vector2.ZERO
	ultimate_fill.size = Vector2(88, 132.0 * (1.0 if locked else missing))
	var ready := state.is_ready()
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 220.0)
	ultimate_card.modulate = Color(1, 1, 1) if not ready else Color(1.0, 1.0 - 0.15 * pulse, 0.8 + 0.2 * pulse)
	if fan_mode:  # locked / charging: a dim frame; ready: the full gold frame and a discreet glow
		ultimate_frame.modulate = Color(0.5, 0.5, 0.55) if not ready else Color(1.0, 1.0, 0.85 + 0.15 * pulse)
	ultimate_key.visible = ready


func _build_vignette() -> TextureRect:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	gradient.colors = PackedColorArray(
		[Color(0.8, 0.05, 0.12, 0.0), Color(0.8, 0.05, 0.12, 0.0), Color(0.8, 0.05, 0.12, 0.9)]
	)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 128
	texture.height = 72
	var rect := TextureRect.new()
	rect.name = "CriticalVignette"
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.modulate.a = 0.0
	rect.visible = false
	return rect


func _build_mana_block() -> Control:
	var row := HBoxContainer.new()
	row.name = "ManaRow"
	row.position = MANA_POS  # touch: top-left; desktop: re-centred under the fan by _layout()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	mana_orbs = ManaOrbs.new()
	mana_orbs.name = "ManaOrbs"
	mana_orbs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(mana_orbs)
	return row


## A reveal starts: whatever finger is on the touch controls is dropped so it can never fire when it lifts.
func _on_reveal_started(_card: StringName) -> void:
	if touch_controls != null:
		touch_controls.cancel_everything()


func _build_badge() -> Control:
	var icon := InventoryIcon.new()  # a fan of tarot backs + a discreet Tab keycap: no permanent instruction text
	icon.name = "InventoryBadge"
	icon.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	icon.offset_right = -UiTokens.MARGIN
	icon.offset_left = -UiTokens.MARGIN - icon.custom_minimum_size.x
	icon.offset_top = 16.0
	icon.offset_bottom = 16.0 + icon.custom_minimum_size.y
	# the old text box is gone; its count only survives as data (tooltip/tests), never drawn
	capacity_label = UiTokens.label("")
	capacity_label.name = "Capacity"
	capacity_label.visible = false
	icon.add_child(capacity_label)
	return icon


func _build_hand() -> Control:
	# the fan (poses computed by HudGeometry), on desktop and on touch alike
	var row: Control = HandFan.new()
	row.name = "Slots"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fan = row as HandFan
	for i in AbilityTuning.EQUIPPED_SLOTS:
		var slot := Control.new()
		slot.name = "Slot%d" % (i + 1)
		slot.custom_minimum_size = Vector2(88, SLOT_HEIGHT)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var card := CardWidget.new()
		card.name = "Card"
		card.fan_overlay = true  # the fan: no key tag (it would sit on the ammunition row), single ammo row
		card.show_charge_pips = false
		slot.add_child(card)
		fan.add_slot(slot)
		_slots.append(slot)
		cards.append(card)
		_was_ready.append(true)
		_was_selected.append(false)
	return row


func _process(delta: float) -> void:
	if player == null or not visible:
		return
	_layout(delta)
	_refresh()


## The aim cursor (real mouse in play; the scripted one in a deterministic scenario). No cursor yet = off-screen.
func _pointer_position() -> Vector2:
	if touch_layout or player == null or player.card_aim == null or not player.card_aim.cursor_available():
		return Vector2(-10000.0, -10000.0)  # a finger is not a hovering cursor
	return player.card_aim.cursor_view_position()


## Bottom-centre anchored placement of the mana row, the Ultimate and the full-rect parts, every frame it is
## cheap and follows any viewport change. The mana row slides to its new centre (150-200 ms) when the capacity grows.
func _layout(delta: float) -> void:
	var root := get_node("Root") as Control
	var view := root.size
	if view.x <= 0.0:
		return
	if view != _view:
		_view = view
		fan.size = Vector2(view.x, HudGeometry.to_view(Vector2(0.0, 355.0), view).y)
		var rect := HudGeometry.ultimate_rect(view)
		var s := HudGeometry.scale_for(view)
		transformation_slot.set_anchors_preset(Control.PRESET_TOP_LEFT)
		transformation_slot.position = rect.position
		var card_view := HudGeometry.ULT_CARD * s
		ultimate_card.scale = card_view / ultimate_card.size
		ultimate_card.position = Vector2(2.0, 2.0) * s
		ultimate_frame.position = Vector2.ZERO
		ultimate_frame.size = rect.size
		var lock_side := roundf(14.0 * s)
		ultimate_lock.size = Vector2(lock_side, lock_side)
		ultimate_lock.position = (rect.size - ultimate_lock.size) * 0.5
	var mana_row := get_node_or_null("Root/ManaRow") as Control
	if mana_row != null and mana_orbs.pool != null:
		var width := mana_orbs.custom_minimum_size.x
		# RC3-P1: the orbs sit INSIDE the bar's wing strip; on small screens the row shrinks to stay inside it
		var fit := clampf(HudGeometry.BAR_INNER_H * HudGeometry.scale_for(view) / float(UiTokens.ORB), 0.4, 1.0)
		fit = minf(fit, HudGeometry.MANA_MAX_WIDTH * HudGeometry.scale_for(view) / maxf(width, 1.0))
		mana_row.scale = Vector2.ONE * fit
		width *= fit
		var y := HudGeometry.to_view(HudGeometry.MANA_CENTER, view).y - float(UiTokens.ORB) * fit * 0.5
		var target_x := HudGeometry.to_view(HudGeometry.MANA_CENTER, view).x - width * 0.5  # grows both ways
		if _mana_x == INF or not UiTokens.motion_on():
			_mana_x = target_x
		else:
			_mana_x = lerpf(_mana_x, target_x, 1.0 - exp(-delta / 0.06))
		mana_row.position = Vector2(roundf(_mana_x), roundf(y))


## Pulls the state from the player (cheap: 3 cards). Public so a test can refresh without waiting a frame.
func _refresh() -> void:
	var mana := player.mana
	var slots_row := get_node_or_null("Root/Slots") as Control
	if slots_row == null:
		slots_row = cards[0].get_parent().get_parent() as Control
	var menu_open := player.is_menu_open()
	slots_row.visible = not menu_open  # the draw table shows the hand itself; no duplicate behind it
	if base_center != null:
		base_center.visible = not menu_open
	var selected_slot := -1
	var badge := get_node_or_null("Root/InventoryBadge") as Control
	if badge != null:
		badge.visible = not player.is_menu_open() and not touch_layout  # the menu has its own "Continuar (Tab)" button
	if mana_orbs.pool != mana:
		mana_orbs.bind(mana)
	capacity_label.text = "Inventário %d/%d" % [player.run_cards.owned.size(), player.run_cards.capacity]
	_bind_health()
	_refresh_ultimate()
	for i in cards.size():
		var id := player.loadout.ability_at(i)
		var def := AbilityTuning.get_def(id) if id != &"" else null
		var card := cards[i]
		if card.def != def:
			card.bind(def)
		if def == null:
			card.set_state(0.0, 0.0, 0, -1, false)
			card.cost_text_override = ""
			continue
		var holding_here := player.upgrade_activator.is_holding and player.upgrade_activator.slot == i
		var left := player.cooldowns.remaining(id)
		var fraction := player.cooldowns.fraction(id)
		card.cost_text_override = ""
		if def.kind == AbilityDef.Kind.UNLOCK:  # a power card costs no mana: the 0.5 s hold fills the card instead
			card.cost_text_override = "poder"
			left = 0.5 * (1.0 - player.upgrade_activator.progress()) if holding_here else 0.0
			fraction = 1.0 - player.upgrade_activator.progress() if holding_here else 0.0
		var missing := (
			0
			if CardCharges.can_afford(player.run_cards, mana, def) or def.kind == AbilityDef.Kind.UNLOCK
			else ceili(def.mana_cost - mana.current - 1e-4)
		)
		var selected := id == player.selected_shot and def.kind != AbilityDef.Kind.UNLOCK
		if touch_layout:  # twin-stick: the highlighted card is the one the player tapped (the action button's card)
			selected = touch_selected_slot == i
		card.preparing = id == player.preparing
		card.set_charges(
			player.run_cards.charges.of(CardCharges.unit_of(player.run_cards, id)), def.charges_per_activation
		)
		card.set_state(left, fraction, missing, -1, selected)
		if selected:
			selected_slot = i
		if selected != _was_selected[i]:
			_was_selected[i] = selected
		var is_ready := player.cooldowns.is_ready(id)
		if is_ready and not _was_ready[i]:
			card.pulse_ready()  # the ability is back
		_was_ready[i] = is_ready
	fan.selected = selected_slot
	_refresh_ammo(selected_slot)
	if player.denied_serial != _seen_denials:
		_seen_denials = player.denied_serial
		mana_orbs.flash_denied()  # not enough mana: the units blink red ...
		for i in cards.size():
			if player.loadout.ability_at(i) == player.last_denied_id:
				cards[i].deny()  # ... and the refused card shakes


## The ONE ammunition row: the charges of the SELECTED card (never the hovered one). Hidden without a selection or when
## the card has no per-activation charges.
func _refresh_ammo(selected_slot: int) -> void:
	var total := 0
	var left := 0
	if selected_slot >= 0 and not player.is_menu_open():
		var def := cards[selected_slot].def
		if def != null:
			total = def.charges_per_activation
			left = player.run_cards.charges.of(CardCharges.unit_of(player.run_cards, def.id))
	ammo.set_state(total, left)
	ammo.visible = ammo.total > 1 and not player.is_menu_open()


## Probe for tests/scenarios: is the card in `slot` shown as unavailable (cooldown, no mana, exhausted or empty)?
func slot_unavailable(slot: int) -> bool:
	var card := cards[slot]
	return card.def == null or not card.is_available()


# ---- life: critical state, damage and heal feedback --------------------------------------------------------------


func _bind_health() -> void:
	if _health_bound or player.health == null:
		return
	_health_bound = true
	_last_health = player.health.current_health
	player.health.health_changed.connect(_on_health_changed)
	_on_health_changed(player.health.current_health)


func _on_health_changed(current: int) -> void:
	var was := _last_health
	_last_health = current
	_set_critical(current > 0 and current <= CRITICAL_UNITS)
	var bar: LifeTriangles = Hud.health_bar
	if bar == null or was < 0 or not UiTokens.motion_on():
		return
	if current < was:  # damage: a short shake and a white flash
		var origin := bar.position.x
		var tween := bar.create_tween()
		for dx: float in [6.0, -6.0, 3.0, 0.0]:
			tween.tween_property(bar, "position:x", origin + dx, UiTokens.T_SHAKE)
		bar.modulate = Color(2.0, 2.0, 2.0)
		tween.parallel().tween_property(bar, "modulate", Color.WHITE, UiTokens.T_MED)
	elif current > was:  # heal: a soft glow that settles
		bar.modulate = Color(1.5, 1.7, 1.5)
		bar.create_tween().tween_property(bar, "modulate", Color.WHITE, UiTokens.T_SLOW)


func _set_critical(on: bool) -> void:
	if on == critical:
		return
	critical = on
	if _critical_tween != null and _critical_tween.is_valid():
		_critical_tween.kill()
	_vignette.visible = on
	if not on:
		_vignette.modulate.a = 0.0
		return
	if not UiTokens.motion_on():
		_vignette.modulate.a = 0.14
		return
	_critical_tween = create_tween().set_loops()  # slow pulse: 1.2 s per cycle
	_critical_tween.tween_property(_vignette, "modulate:a", 0.2, 0.6).set_trans(Tween.TRANS_SINE)
	_critical_tween.tween_property(_vignette, "modulate:a", 0.08, 0.6).set_trans(Tween.TRANS_SINE)
