class_name AbilityHud
extends CanvasLayer
## M3.5 HUD (first slice): mana bar, the 3 equipped abilities with key, mana cost, cooldown fill and an
## "unavailable" dimming, plus a reserved empty slot for the future transformation bar (no M5 ultimate yet).
## Built in code (no scene), every control ignores the mouse so a click on it never swallows an attack.

const SLOT_SIZE := Vector2(74, 92)
const BAR_SIZE := Vector2(236, 14)
const COL_PANEL := Color(0.07, 0.07, 0.16, 0.86)
const COL_BORDER := Color(0.45, 0.38, 0.85, 0.9)
const COL_MANA := Color(0.36, 0.56, 1.0)
const COL_MANA_BG := Color(0.05, 0.06, 0.2, 0.9)
const COL_TEXT := Color(0.92, 0.9, 1.0)
const COL_READY := Color(0.55, 1.0, 0.8)
const COL_DENIED := Color(1.0, 0.25, 0.3)
const COL_DIM := Color(0.0, 0.0, 0.05, 0.62)

var player: Player

## nodes other code (tests, scenarios) can read
var mana_fill: ColorRect
var mana_label: Label
## the empty, reserved area for the future transformation bar
var transformation_slot: Control
var _slots: Array[Dictionary] = []
var _was_ready: Array[bool] = []
var _seen_denials := 0


func _ready() -> void:
	layer = 2
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var column := VBoxContainer.new()
	column.name = "Column"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_END
	column.add_theme_constant_override("separation", 6)
	column.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	column.grow_vertical = Control.GROW_DIRECTION_BEGIN
	column.offset_bottom = -10.0
	root.add_child(column)
	column.add_child(_build_resource_row())
	column.add_child(_build_slot_row())


func _build_resource_row() -> Control:
	var row := HBoxContainer.new()
	row.name = "ResourceRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	var bar := Panel.new()
	bar.name = "ManaBar"
	bar.custom_minimum_size = BAR_SIZE
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("panel", _box(COL_MANA_BG, COL_BORDER))
	mana_fill = ColorRect.new()
	mana_fill.name = "Fill"
	mana_fill.color = COL_MANA
	mana_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mana_fill.position = Vector2(2, 2)
	mana_fill.size = Vector2(BAR_SIZE.x - 4.0, BAR_SIZE.y - 4.0)
	bar.add_child(mana_fill)
	mana_label = _label("", 11)
	mana_label.name = "Value"
	mana_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	mana_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mana_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(mana_label)
	row.add_child(bar)
	# reserved: the transformation bar of a later milestone
	transformation_slot = Control.new()
	transformation_slot.name = "TransformationSlot"
	transformation_slot.custom_minimum_size = Vector2(60, BAR_SIZE.y)
	transformation_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(transformation_slot)
	return row


func _build_slot_row() -> Control:
	var row := HBoxContainer.new()
	row.name = "Slots"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	for i in AbilityTuning.EQUIPPED_SLOTS:
		var panel := Panel.new()
		panel.name = "Slot%d" % (i + 1)
		panel.custom_minimum_size = SLOT_SIZE
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_theme_stylebox_override("panel", _box(COL_PANEL, COL_BORDER))
		var key := _label(str(i + 1), 12)
		key.position = Vector2(6, 3)
		var title := _label("", 12)
		title.position = Vector2(0, 26)
		title.size = Vector2(SLOT_SIZE.x, 18)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var gem := ColorRect.new()
		gem.position = Vector2(SLOT_SIZE.x / 2.0 - 9.0, 8)
		gem.size = Vector2(18, 14)
		gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cost := _label("", 12)
		cost.position = Vector2(0, 68)
		cost.size = Vector2(SLOT_SIZE.x, 18)
		cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cost.add_theme_color_override("font_color", COL_MANA.lightened(0.25))
		var dim := ColorRect.new()
		dim.color = COL_DIM
		dim.position = Vector2(1, 1)
		dim.size = SLOT_SIZE - Vector2(2, 2)
		dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var flash := ColorRect.new()  # feedback overlay: green pulse = ready again, red pulse = not enough mana
		flash.color = Color(1, 1, 1, 0)
		flash.position = Vector2(1, 1)
		flash.size = SLOT_SIZE - Vector2(2, 2)
		flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sweep := ColorRect.new()  # the cooldown: drains from the top as the ability comes back
		sweep.color = Color(0.8, 0.8, 1.0, 0.28)
		sweep.position = Vector2(1, 1)
		sweep.size = Vector2(SLOT_SIZE.x - 2.0, 0.0)
		sweep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for n: Control in [gem, key, title, cost, dim, sweep, flash]:
			panel.add_child(n)
		row.add_child(panel)
		_slots.append(
			{"panel": panel, "title": title, "gem": gem, "cost": cost, "dim": dim, "sweep": sweep, "flash": flash}
		)
		_was_ready.append(true)
	return row


func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(4)
	return box


func _label(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", COL_TEXT)
	return label


func _process(_delta: float) -> void:
	if player == null or not visible:
		return
	_refresh()


## Pulls the state from the player (cheap: 3 slots). Public so a test can refresh without waiting a frame.
func _refresh() -> void:
	var mana := player.mana
	mana_fill.size.x = (BAR_SIZE.x - 4.0) * mana.fraction()
	mana_label.text = "%d / %d" % [floori(mana.current), roundi(mana.maximum)]
	for i in _slots.size():
		var id := player.loadout.ability_at(i)
		var s := _slots[i]
		var def := AbilityTuning.get_def(id) if id != &"" else null
		(s["title"] as Label).text = def.display_name if def else "—"
		(s["cost"] as Label).text = "%d MP" % roundi(def.mana_cost) if def else ""
		(s["gem"] as ColorRect).color = CombatFx.element_color(def.element) if def else Color(0, 0, 0, 0)
		var cd_fraction := player.cooldowns.fraction(id) if def else 0.0
		(s["sweep"] as ColorRect).size.y = (SLOT_SIZE.y - 2.0) * cd_fraction
		var usable := def != null and player.cooldowns.is_ready(id) and mana.can_spend(def.mana_cost)
		(s["dim"] as ColorRect).visible = not usable
		var is_ready := def != null and player.cooldowns.is_ready(id)
		if is_ready and not _was_ready[i]:
			_pulse(s["flash"], COL_READY)  # the ability is back
		_was_ready[i] = is_ready
	if player.denied_serial != _seen_denials:
		_seen_denials = player.denied_serial
		_pulse(mana_fill, COL_DENIED, 0.55)  # not enough mana: the bar blinks red ...
		for i in _slots.size():
			if player.loadout.ability_at(i) == player.last_denied_id:
				_pulse(_slots[i]["flash"], COL_DENIED)  # ... and so does the slot that was refused


## A quick colour pulse over `rect` (a ColorRect). The bar variant (mana_fill) tints it and returns to its colour.
func _pulse(rect: ColorRect, color: Color, strength := 0.5) -> void:
	var tween := create_tween()
	if rect == mana_fill:
		rect.color = color
		tween.tween_property(rect, "color", COL_MANA, 0.35)
	else:
		rect.color = Color(color.r, color.g, color.b, strength)
		tween.tween_property(rect, "color:a", 0.0, 0.35)


## Probe for tests/scenarios: is the ability in `slot` shown as unavailable?
func slot_unavailable(slot: int) -> bool:
	return (_slots[slot]["dim"] as ColorRect).visible
