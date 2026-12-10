class_name AbilityHud
extends CanvasLayer
## Gameplay HUD "Altar de tarô" (Sprint 07): mana units under the hearts (top-left), the inventory badge (top-right) and
## the hand of 3 CardWidgets (bottom centre). Nothing else is permanent: no "cards x/12", no "shot: ..." line, no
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
## hand position a finger is aiming right now (touch); -1 = none. Shown as the "preparing" brackets.
var touch_aim_slot := -1
## Android: the hand is laid out by TouchLayout (absolute, bigger cards) and the touch controls exist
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
	root.add_child(_build_mana_block())
	root.add_child(_build_badge())
	root.add_child(_build_hand())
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


## Places the hand, the ultimate and the top corners from TouchLayout (touch devices only; the cards stay the same
## CardWidgets, just bigger and anchored to the right thumb). `insets` keeps everything inside the safe area.
func apply_touch_layout(layout: Dictionary, insets: Vector4) -> void:
	if not touch_layout:
		return
	var row := get_node_or_null("Root/Slots") as Control
	var rects: Array = layout["cards"]
	for i in _slots.size():
		var slot := _slots[i]
		slot.scale = Vector2.ONE * TouchLayout.CARD_SCALE
		slot.position = (rects[i] as Rect2).position - Vector2(0.0, (SLOT_HEIGHT - 132.0) * TouchLayout.CARD_SCALE)
	if row != null:
		row.position = Vector2.ZERO
	var ult := layout["ultimate"] as Rect2
	transformation_slot.set_anchors_preset(Control.PRESET_TOP_LEFT)
	transformation_slot.position = ult.position
	var mana := get_node_or_null("Root/ManaRow") as Control
	if mana != null:
		mana.position = layout["mana_origin"]
	var top := Hud.get_node_or_null("CanvasLayer") as CanvasLayer
	if top != null:
		top.offset = Vector2(insets.x, insets.y)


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


func _refresh_ultimate() -> void:
	var state := player.run.ultimate
	ultimate_card.visible = state.is_unlocked and not player.is_menu_open()
	if not ultimate_card.visible:
		return
	var missing := 1.0 - state.fraction()
	ultimate_fill.position = Vector2.ZERO
	ultimate_fill.size = Vector2(88, 132.0 * missing)
	var ready := state.is_ready()
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 220.0)
	ultimate_card.modulate = Color(1, 1, 1) if not ready else Color(1.0, 1.0 - 0.15 * pulse, 0.8 + 0.2 * pulse)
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
	row.position = MANA_POS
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
	var row: Control = Control.new() if touch_layout else HBoxContainer.new()
	row.name = "Slots"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not touch_layout:  # desktop: a centred row; touch: absolute slots placed by apply_touch_layout
		(row as HBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 14)
		row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		row.grow_horizontal = Control.GROW_DIRECTION_BOTH
		row.grow_vertical = Control.GROW_DIRECTION_BEGIN
		row.offset_bottom = -HAND_BOTTOM
	for i in AbilityTuning.EQUIPPED_SLOTS:
		var slot := Control.new()
		slot.name = "Slot%d" % (i + 1)
		slot.custom_minimum_size = Vector2(88, SLOT_HEIGHT)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var card := CardWidget.new()
		card.name = "Card"
		card.position = Vector2(0, SLOT_HEIGHT - 132.0)
		card.set_key_text(str(i + 1))
		slot.add_child(card)
		row.add_child(slot)
		_slots.append(slot)
		cards.append(card)
		_was_ready.append(true)
		_was_selected.append(false)
	return row


func _process(_delta: float) -> void:
	if player == null or not visible:
		return
	_refresh()


## Pulls the state from the player (cheap: 3 cards). Public so a test can refresh without waiting a frame.
func _refresh() -> void:
	var mana := player.mana
	var slots_row := get_node_or_null("Root/Slots") as Control
	if slots_row == null:
		slots_row = cards[0].get_parent().get_parent() as Control
	slots_row.visible = not player.is_menu_open()  # the draw table shows the hand itself; no duplicate behind it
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
		card.preparing = id == player.preparing or (touch_aim_slot == i)
		card.set_charges(player.run_cards.charges.of(CardCharges.unit_of(player.run_cards, id)), def.charges_per_activation)
		card.set_state(left, fraction, missing, -1, selected)
		if selected != _was_selected[i]:
			_was_selected[i] = selected
			card.lift_to(-UiTokens.LIFT if selected else 0.0)
		var is_ready := player.cooldowns.is_ready(id)
		if is_ready and not _was_ready[i]:
			card.pulse_ready()  # the ability is back
		_was_ready[i] = is_ready
	if player.denied_serial != _seen_denials:
		_seen_denials = player.denied_serial
		mana_orbs.flash_denied()  # not enough mana: the units blink red ...
		for i in cards.size():
			if player.loadout.ability_at(i) == player.last_denied_id:
				cards[i].deny()  # ... and the refused card shakes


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
	var bar: HealthBar = Hud.health_bar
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
