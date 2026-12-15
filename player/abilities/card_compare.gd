class_name CardCompare
extends PanelContainer
## Attribute panel of a card with optional comparison against another one (Sprint 07, tarot draw / deck). Rows are built
## from the AbilityDefs (= CardDefinitions), so any card shows correctly: Dano, Mana, Recarga (+ Efeito for support
## cards). The delta column always carries a SIGN; colour only reinforces it (better = green, worse = red).
## Fixed column widths: the values and the delta can never overlap.

const COL_ICON := 28.0
const COL_LABEL := 84.0
const COL_VALUES := 140.0
const COL_DELTA := 72.0

var title_label: Label
var body_label: Label
var rows: Array[Dictionary] = []  # {name, icon, value, delta, better} of the rows now shown (probe)
var _grid: GridContainer


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(COL_ICON + COL_LABEL + COL_VALUES + COL_DELTA + 36, 0)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 8)
	title_label = UiTokens.label("", UiTokens.FONT_BODY, UiTokens.GOLD)
	column.add_child(title_label)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid.add_theme_constant_override("h_separation", 0)
	_grid.add_theme_constant_override("v_separation", 8)
	column.add_child(_grid)
	body_label = UiTokens.label("", UiTokens.FONT_BODY, UiTokens.MUTED)
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_label.custom_minimum_size.x = COL_ICON + COL_LABEL + COL_VALUES + COL_DELTA
	column.add_child(body_label)
	add_child(column)
	add_theme_stylebox_override("panel", UiOrnament.panel_style(UiOrnament.Frame.NEBULA, 16.0))
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false


## Shows `def`; with `versus` (the card it would replace) every row gets "old -> new" and a signed delta.
func show_card(def: AbilityDef, versus: AbilityDef = null, slot_label := "") -> void:
	if def == null:
		visible = false
		return
	visible = true
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	rows.clear()
	title_label.text = def.display_name
	if versus != null:
		title_label.text = "%s  ->  %s" % [def.display_name, slot_label if slot_label != "" else versus.display_name]
	body_label.text = def.description
	if def.kind == AbilityDef.Kind.SHOT:
		_row("Dano", "dano", _damage(def), _damage(versus) if versus else NAN, true)
	_row("Mana", "mana", float(roundi(def.mana_cost)), float(roundi(versus.mana_cost)) if versus else NAN, false)
	_row("Recarga", "recarga", def.cooldown, versus.cooldown if versus else NAN, false, "s")
	if def.kind == AbilityDef.Kind.INSTANT:
		_row_text("Efeito", "vitalidade", def.effect_text())


static func _damage(def: AbilityDef) -> float:
	return def.damage_mult * AbilityTuning.BASE_DAMAGE if def != null else NAN


## "2,5" / "3" / "0,35": comma decimals, no trailing zeros.
static func fmt(value: float, unit := "") -> String:
	var text := ("%d" % roundi(value)) if is_equal_approx(value, roundf(value)) else ("%.2f" % value).rstrip("0")
	return text.replace(".", ",") + unit


func _row(label: String, icon_name: String, value: float, other: float, higher_is_better: bool, unit := "") -> void:
	var has_other := not is_nan(other)
	var values_text := fmt(value, unit)
	var delta_text := ""
	var better := 0
	if has_other:
		values_text = "%s -> %s" % [fmt(other, unit), fmt(value, unit)]
		var delta := value - other
		if not is_zero_approx(delta):
			delta_text = ("+" if delta > 0.0 else "-") + fmt(absf(delta), unit)
			better = 1 if (delta > 0.0) == higher_is_better else -1
	_cells(label, icon_name, values_text, delta_text, better)
	rows.append({"name": label, "icon": icon_name, "value": values_text, "delta": delta_text, "better": better})


func _row_text(label: String, icon_name: String, text: String) -> void:
	_cells(label, icon_name, text, "", 0)
	rows.append({"name": label, "icon": icon_name, "value": text, "delta": "", "better": 0})


func _cells(label: String, icon_name: String, values_text: String, delta_text: String, better: int) -> void:
	var icon := TextureRect.new()
	icon.texture = UiTokens.icon(icon_name, 24)
	icon.custom_minimum_size = Vector2(COL_ICON, 24)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid.add_child(icon)
	_grid.add_child(_cell(label, COL_LABEL, HORIZONTAL_ALIGNMENT_LEFT, UiTokens.PAPER))
	_grid.add_child(_cell(values_text, COL_VALUES, HORIZONTAL_ALIGNMENT_LEFT, UiTokens.PAPER))
	var color := UiTokens.OK if better > 0 else (UiTokens.DANGER if better < 0 else UiTokens.PAPER)
	_grid.add_child(_cell(delta_text, COL_DELTA, HORIZONTAL_ALIGNMENT_RIGHT, color))


func _cell(text: String, width: float, align: HorizontalAlignment, color: Color) -> Label:
	var label := UiTokens.label(text, UiTokens.FONT_BODY, color)
	label.custom_minimum_size = Vector2(width, 24)
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	return label
