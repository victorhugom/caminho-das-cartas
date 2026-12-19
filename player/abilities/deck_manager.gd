class_name DeckManager
extends CanvasLayer
## Deck management before the journey (M3 final refinement, D-84): ONE screen, replacing the old three rows of repeated
## cards. The available cards (every deck card that is not equipped) lie in a fan at the top; the three equipment
## slots (keys 1, 2, 3) are at the bottom. Each widget is one REAL card unit of `RunCardState` (nothing is duplicated
## for display): the rules (equip / swap / return / pinned basic card) live in RunCardState, this class only shows
## them and asks. Works from 1 to 12 cards and with empty slots.
##
## THREE separate things (M4.3): the PERMANENT COLLECTION (every unlocked card, no limit, lives in the PlayerProfile
## and is only ever changed by unlocking), the JOURNEY DECK (the cards taken on this run, at most 12, `RunCardState`)
## and the EQUIPPED HAND (3 slots, a subset of the deck). This screen shows the deck fan and the hand; the "Coleção"
## button opens the collection panel, where the player picks which unlocked cards the journey takes. Taking a card out
## of the journey NEVER removes it from the collection. The collection is only reachable here (never in combat).
##
## Asked once per run, when the player first tries to leave the lobby. During the exploration the deck is NOT open to
## free changes: the in-run changes stay the 3 options of the tarot draw (the ritual), so the shuffle keeps its value.
##
## Interactions (all through the same logic, so mouse, click-to-equip and tests behave alike):
##  * drag a card from the fan to a slot (equip / replace), between slots (swap), or from a slot back to the fan;
##  * click a card to select it, then click a slot (equip / swap) or the fan area (return it to the reserve);
##  * dropping anywhere else cancels the transfer: the card glides back;
##  * Esc closes WITHOUT starting the journey.

signal confirmed(chosen: Array[StringName])
## the collection panel took a card into / out of the journey deck
signal journey_changed

const TARGET_RESERVE := -1
const TARGET_NONE := -2
const SLOT_GAP := 28.0
const DRAG_START_PIXELS := 6.0
const HOVER_LIFT := 30.0
const HOVER_SCALE := 1.14
const HOVER_TILT_KEEP := 0.2
const TEXT := Color(0.92, 0.9, 1.0)
const GOLD := Color(1.0, 0.85, 0.45)
const RED := Color(1.0, 0.3, 0.35)

var player: Player
var is_open := false
var selected_unit := -1
var dragging_unit := -1
var hover_unit := -1
var last_message := ""
var last_result := RunCardState.Result.OK
## probes (tests, scenarios): what the screen has done
var equips_done := 0
var returns_done := 0
var cancels_done := 0
var denials_done := 0
var journey_adds := 0
var journey_removes := 0
var journey_denials := 0
var collection_open := false
var collection_button: Button
var mode_button: Button
var collection_label: Label
var tooltip: PanelContainer
var capacity_label: Label

var _root: Control
var _title: Label
var _reserve_hint: Label
var _confirm: Button
var _collection_panel: Control
var _collection_tiles: Dictionary = {}  # card id -> Control
var _collection_count: Label
var _collection_hint: Label
var _tooltip_label: Label
var _slot_panels: Array[Panel] = []
var _slot_frames: Array[DropFrame] = []
var _table_frame: OrnatePanel
var _hand_frame: OrnatePanel
var _title_divider: OrnateDivider
var _hand_title: Label
var _widgets: Dictionary = {}  # unit -> Control
var _tweens: Dictionary = {}  # unit -> Tween
var _press_unit := -1
var _press_pos := Vector2.ZERO
var _drag_offset := Vector2.ZERO
var _on_done := Callable()
var _was_paused := false


func _ready() -> void:
	layer = 12
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.gui_input.connect(_on_root_input)
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.06, 0.62)  # playtest RC12: the same veil as the tarot draw screen (the world shows through)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	_root.theme = UiTokens.theme()
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# the same ornate frames as the tarot draw: the table (cards available) and the hand (equipped)
	_table_frame = OrnatePanel.new()
	_table_frame.name = "TableFrame"
	_table_frame.kind = UiOrnament.Frame.NEBULA
	_table_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_table_frame)
	_hand_frame = OrnatePanel.new()
	_hand_frame.name = "HandFrame"
	_hand_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hand_frame)
	_title_divider = OrnateDivider.new()
	_title_divider.name = "TitleDivider"
	_title_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_title_divider)
	_title = _label("PREPARAR A JORNADA", UiTokens.FONT_TITLE)
	_title.add_theme_color_override("font_color", UiTokens.GOLD)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_title)
	_hand_title = _label("MÃO DE COMBATE", UiTokens.FONT_BODY)
	_hand_title.add_theme_color_override("font_color", UiTokens.GOLD)
	_hand_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_hand_title)
	capacity_label = _label("", 14)
	capacity_label.name = "Capacity"
	_root.add_child(capacity_label)
	_reserve_hint = _label("Cartas disponíveis", 12)
	_reserve_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_reserve_hint)
	for slot in AbilityTuning.EQUIPPED_SLOTS:
		var panel := Panel.new()
		panel.name = "Slot%d" % slot
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.size = CardView.SIZE + Vector2(10, 10)
		panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())  # the kit's DropFrame below draws the space
		_root.add_child(panel)
		var frame := DropFrame.new()
		frame.name = "Frame"
		frame.size = panel.size
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(frame)
		_slot_frames.append(frame)
		var number := _label(str(slot + 1), 16)
		number.position = Vector2(4, panel.size.y + 2.0)
		number.size = Vector2(panel.size.x - 8.0, 20)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		panel.add_child(number)
		_slot_panels.append(panel)
	_confirm = Button.new()
	_confirm.name = "Confirm"
	_confirm.text = "Começar a jornada"
	_confirm.custom_minimum_size = Vector2(180, 32)
	_confirm.add_theme_stylebox_override("normal", UiOrnament.button_style(UiOrnament.Btn.HOVER))  # the way forward
	_confirm.add_theme_color_override("font_color", UiTokens.GOLD)
	_confirm.pressed.connect(_on_confirm_pressed)
	_root.add_child(_confirm)
	_build_collection_ui()
	_build_tooltip()
	get_viewport().size_changed.connect(_on_resized)


func _exit_tree() -> void:
	if Player.reparenting:
		return
	if is_open:
		close(false)


# ---- open / close ------------------------------------------------------------------------------------------------


func open(on_done := Callable()) -> void:
	if is_open or player == null:
		return
	_on_done = on_done
	is_open = true
	visible = true
	selected_unit = -1
	dragging_unit = -1
	hover_unit = -1
	last_message = ""
	collection_open = false
	_collection_panel.visible = false
	_was_paused = get_tree().paused
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if not player.run_cards.changed.is_connected(_on_cards_changed):
		player.run_cards.changed.connect(_on_cards_changed)
	_sync_widgets()
	_layout_static()
	_refresh()
	_place_all(false)
	_intro()


## `finish` = the journey starts (confirm); false = the screen is only dismissed (Esc), nothing is confirmed.
func close(finish: bool) -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	get_tree().paused = _was_paused
	if player != null and player.run_cards.changed.is_connected(_on_cards_changed):
		player.run_cards.changed.disconnect(_on_cards_changed)
	if finish and _on_done.is_valid():
		_on_done.call()


func _on_confirm_pressed() -> void:
	if not is_open:
		return
	if not player.run_cards.hand_has_shot():  # no dead end (D-88): any shot card will do, none is mandatory
		denials_done += 1
		_say("Equipe ao menos uma carta de tiro")
		_play("deny", 0.7)
		_refresh()
		return
	player.run.confirm_build()  # once per run; an already confirmed run (a test hook) just closes the screen
	var picked := player.run_cards.equipped_ids()
	_remember_journey()
	close(true)
	confirmed.emit(picked)


## The journey the player prepared is remembered by the profile (real-collection runs only: the dev deck is not a
## player's choice) and told to the dev telemetry.
func _remember_journey() -> void:
	var deck: Array[StringName] = player.run_cards.owned.duplicate()
	var hand := player.run_cards.equipped_ids()
	RunTelemetry.journey(deck, hand)
	if Globals.start_mode != Globals.StartMode.REAL_COLLECTION:
		return
	var deck_ids: Array[String] = []
	for id in deck:
		deck_ids.append(String(id))
	var hand_ids: Array[String] = []
	for id in hand:
		hand_ids.append(String(id))
	var profile := Globals.current_profile()
	if profile.set_journey(deck_ids, hand_ids) == PlayerProfile.Result.DONE:
		Globals.save_profile()


# ---- the permanent collection panel (M4.3) -----------------------------------------------------------------------


func _build_collection_ui() -> void:
	collection_button = Button.new()
	collection_button.name = "CollectionButton"
	collection_button.custom_minimum_size = Vector2(210, 28)
	collection_button.pressed.connect(open_collection)
	_root.add_child(collection_button)
	collection_label = _label("", 12)
	collection_label.name = "CollectionLabel"
	_root.add_child(collection_label)
	mode_button = Button.new()  # debug builds only: the explicit choice between the dev deck and the real collection
	mode_button.name = "ModeButton"
	mode_button.custom_minimum_size = Vector2(170, 24)
	mode_button.add_theme_font_size_override("font_size", 11)
	mode_button.pressed.connect(toggle_start_mode)
	mode_button.visible = OS.is_debug_build()
	_root.add_child(mode_button)
	_collection_panel = Control.new()
	_collection_panel.name = "CollectionPanel"
	_collection_panel.visible = false
	_collection_panel.z_index = 700
	_collection_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_collection_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_collection_panel)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.06, 0.94)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_collection_panel.add_child(dim)
	var title := _label("Coleção permanente", 18)
	title.name = "CollectionTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_collection_panel.add_child(title)
	_collection_count = _label("", 14)
	_collection_count.name = "JourneyCount"
	_collection_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_collection_panel.add_child(_collection_count)
	_collection_hint = _label("", 12)
	_collection_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_collection_panel.add_child(_collection_hint)
	var back := Button.new()
	back.name = "CollectionBack"
	back.text = "Voltar ao baralho"
	back.custom_minimum_size = Vector2(180, 32)
	back.theme = UiTokens.theme()  # ornamental kit button (normal/hover/pressed/focus)
	back.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	back.pressed.connect(close_collection)
	_collection_panel.add_child(back)


## Ids of the permanent collection (profile order).
func _collection_ids() -> Array[StringName]:
	return Globals.current_profile().collection_ids()


## true when the card is part of this journey's deck.
func _in_journey(id: StringName) -> bool:
	return player.run_cards.owned.has(id)


func open_collection() -> void:
	if not is_open or collection_open:
		return
	collection_open = true
	hover_unit = -1
	_update_tooltip()
	_build_collection_tiles()
	_collection_panel.visible = true
	_layout_collection()
	_refresh_collection()
	_play("pick", 1.1)


func close_collection() -> void:
	if not collection_open:
		return
	collection_open = false
	_collection_panel.visible = false
	tooltip.visible = false
	_refresh()
	_place_all(true)


## Takes a collection card into the journey deck, or leaves it out (click on its tile). Never touches the collection.
## Returns true when the deck changed; a full journey (12) refuses the addition and says so.
func toggle_in_journey(id: StringName) -> bool:
	if not _collection_ids().has(id):
		return false
	var cards := player.run_cards
	if _in_journey(id):
		cards.remove_unit(cards.owned.find(id))
		journey_removes += 1
		_say("")
		_play("return", 1.4)
	else:
		if cards.acquire(id) != RunCardState.Result.OK:
			journey_denials += 1
			_say("Jornada cheia: %d/%d" % [cards.owned.size(), cards.capacity])
			_play("deny", 0.8)
			_refresh_collection()
			return false
		journey_adds += 1
		_say("")
		_play("snap", 1.1)
	_refresh_collection()
	journey_changed.emit()
	return true


## Debug toggle (also used by the tests): dev deck <-> real collection, before the journey starts.
func toggle_start_mode() -> void:
	if player.run.build_confirmed:
		return
	var next := (
		Globals.StartMode.REAL_COLLECTION
		if Globals.start_mode == Globals.StartMode.DEV_DECK
		else Globals.StartMode.DEV_DECK
	)
	Globals.switch_start_mode(next)
	_refresh()
	_place_all(true)


func _build_collection_tiles() -> void:
	for tile: Control in _collection_tiles.values():
		tile.queue_free()
	_collection_tiles.clear()
	for id in _collection_ids():
		var tile := CardView.build(id)
		tile.name = "Tile_%s" % id
		tile.mouse_filter = Control.MOUSE_FILTER_STOP
		tile.pivot_offset = CardView.SIZE / 2.0
		tile.gui_input.connect(_on_tile_input.bind(id))
		tile.mouse_entered.connect(_on_tile_hover.bind(id, true))
		tile.mouse_exited.connect(_on_tile_hover.bind(id, false))
		var badge := _label("NOVA", 10)
		badge.name = "NewBadge"
		badge.position = Vector2(4, 3)
		badge.add_theme_color_override("font_color", Color(1.0, 0.86, 0.35))
		badge.add_theme_color_override("font_outline_color", Color(0.1, 0.0, 0.2))
		badge.add_theme_constant_override("outline_size", 4)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.visible = Globals.current_profile().is_new_card(id)
		badge.z_index = 5
		tile.add_child(badge)
		_collection_panel.add_child(tile)
		_collection_tiles[id] = tile


func _layout_collection() -> void:
	var size := get_viewport().get_visible_rect().size
	var title := _collection_panel.get_node("CollectionTitle") as Label
	title.position = Vector2(size.x / 2.0 - 200.0, 18.0)
	title.size = Vector2(400, 26)
	_collection_count.position = Vector2(size.x / 2.0 - 200.0, 50.0)
	_collection_count.size = Vector2(400, 22)
	_collection_hint.position = Vector2(size.x / 2.0 - 260.0, 76.0)
	_collection_hint.size = Vector2(520, 18)
	var columns := maxi(1, mini(_collection_tiles.size(), int((size.x - 80.0) / (CardView.SIZE.x + 16.0))))
	var rows := ceili(float(_collection_tiles.size()) / columns)
	var cell := CardView.SIZE + Vector2(16.0, 22.0)
	var origin := Vector2(size.x / 2.0 - columns * cell.x / 2.0, 120.0)
	var index := 0
	for id: StringName in _collection_tiles:
		(_collection_tiles[id] as Control).position = origin + Vector2(index % columns, index / columns) * cell
		index += 1
	var back := _collection_panel.get_node("CollectionBack") as Button
	back.position = Vector2(size.x / 2.0 - 90.0, minf(size.y - 46.0, origin.y + rows * cell.y + 20.0))


## Tiles show what the journey takes: lit and raised when in, dimmed when left in the collection.
func _refresh_collection() -> void:
	var cards := player.run_cards
	_collection_count.text = (
		"Levando %d/%d cartas · Coleção: %d" % [cards.owned.size(), cards.capacity, _collection_tiles.size()]
	)
	_collection_count.add_theme_color_override("font_color", RED if cards.is_full() else TEXT)
	_collection_hint.text = (
		last_message
		if last_message != ""
		else "Clique numa carta para levá-la ou deixá-la. Deixar uma carta aqui não a remove da coleção."
	)
	for id: StringName in _collection_tiles:
		var tile := _collection_tiles[id] as Control
		var taken := _in_journey(id)
		CardView.set_glow(tile, taken)
		tile.modulate = Color.WHITE if taken else Color(0.55, 0.55, 0.65, 0.9)
		var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tween.tween_property(tile, "scale", Vector2.ONE * (1.08 if taken else 1.0), 0.12).set_trans(Tween.TRANS_BACK)


func _on_tile_input(event: InputEvent, id: StringName) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		toggle_in_journey(id)
		_tile_tooltip(id)


func _on_tile_hover(id: StringName, on: bool) -> void:
	if on:
		_tile_tooltip(id)
	else:
		tooltip.visible = false


## Looking at a collection card (its tooltip) is examining it: the "NOVA" marker goes away for good (saved at once).
func _examine(id: StringName) -> void:
	var profile := Globals.current_profile()
	if profile.mark_examined(id) != PlayerProfile.Result.DONE:
		return
	Globals.save_profile()
	var tile := _collection_tiles.get(id) as Control
	if tile != null and tile.has_node("NewBadge"):
		tile.get_node("NewBadge").visible = false
	_refresh()


func _tile_tooltip(id: StringName) -> void:
	var tile := _collection_tiles.get(id) as Control
	if tile == null:
		return
	_examine(id)
	_tooltip_label.text = tooltip_text(id)
	tooltip.visible = true
	tooltip.reset_size()
	var size := get_viewport().get_visible_rect().size
	var at := tile.position + Vector2(CardView.SIZE.x + 14.0, 0.0)
	if at.x + tooltip.size.x > size.x - 8.0:
		at.x = tile.position.x - tooltip.size.x - 14.0
	var max_at := size - tooltip.size - Vector2(8, 8)
	tooltip.position = Vector2(clampf(at.x, 8.0, max_at.x), clampf(at.y, 8.0, max_at.y))


# ---- the transfer rules (shared by mouse, click and tests) -------------------------------------------------------


## Moves `unit` to `target`: a slot index (equip / replace / swap), TARGET_RESERVE (back to the fan) or TARGET_NONE
## (a cancelled transfer: nothing changes, the card glides back). Returns the rule's result.
## Before the journey the hand is free to edit (any card, any slot, empty slots allowed); only "Começar a jornada"
## requires a shot card in hand (D-88).
func drop(unit: int, target: int) -> RunCardState.Result:
	var cards := player.run_cards
	var result := RunCardState.Result.OK
	if target >= 0:
		result = cards.equip(unit, target)
		if result == RunCardState.Result.OK:
			equips_done += 1
			_say("")
			_play("snap", 1.0 + 0.08 * target)
			_snap_feedback(target)
	elif target == TARGET_RESERVE:
		var slot := cards.equipped.find(unit)
		if slot >= 0:
			result = cards.unequip(slot)
			if result == RunCardState.Result.OK:
				returns_done += 1
				_say("")
				_play("return", 1.5)
	else:
		cancels_done += 1
		_say("Transferência cancelada")
	last_result = result
	selected_unit = -1
	_refresh()
	_place_all(true)
	return result


## Click alternative, step 1: select a card (clicking the selected one again deselects it).
func click_unit(unit: int) -> void:
	selected_unit = -1 if selected_unit == unit else unit
	if selected_unit >= 0:
		_play("pick", 1.3)
	_refresh()
	_place_all(true)


## Click alternative, step 2: the selected card goes to this slot; with nothing selected, an occupied slot
## selects its card.
func click_slot(slot: int) -> void:
	if selected_unit >= 0:
		drop(selected_unit, slot)
	elif player.run_cards.equipped[slot] >= 0:
		click_unit(player.run_cards.equipped[slot])


## Click alternative, step 2 (return): the selected card goes back to the reserve.
func click_reserve() -> void:
	if selected_unit >= 0:
		drop(selected_unit, TARGET_RESERVE)


## What a pointer at `point` would do on release: a slot, the reserve area or nothing.
func target_at(point: Vector2) -> int:
	for slot in _slot_panels.size():
		if _slot_panels[slot].get_rect().grow(8.0).has_point(point):
			return slot
	var area_bottom := _slot_panels[0].position.y - 40.0
	if point.y < area_bottom:
		return TARGET_RESERVE
	return TARGET_NONE


## The card under `point` (front-most first), or -1.
func card_at(point: Vector2) -> int:
	var best := -1
	var best_z := -99999
	for unit: int in _widgets:
		var widget := _widgets[unit] as Control
		var local := widget.get_transform().affine_inverse() * point
		if Rect2(Vector2.ZERO, widget.size).has_point(local) and widget.z_index > best_z:
			best = unit
			best_z = widget.z_index
	return best


## state probes of the M4.3 scenarios: the permanent collection as text and the journey deck size
var collection_text: String:
	get:
		var parts: Array[String] = []
		for id in Globals.current_profile().collection_ids():
			parts.append(String(id))
		return ",".join(parts)
var deck_count: int:
	get:
		return player.run_cards.owned.size()


## Test hook (scenarios): the REAL-collection start with a fresh in-memory profile that owns the basic card plus
## `unlocked`; the run is built from the profile's journey plan and the journey is NOT confirmed.
func _debug_real_collection(unlocked: Array) -> void:
	Globals.start_mode = Globals.StartMode.REAL_COLLECTION
	Globals.profile = PlayerProfile.create_new(4242)
	for id in unlocked:
		Globals.profile.unlock_card(StringName(id), "")
	var build := Globals.starting_build()
	Globals.run = RunState.new_run(build["hand"], build["reserve"], 7)
	player.run = Globals.run
	player.run_cards = player.run.cards
	player.mana = player.run.mana
	player.cooldowns = player.run.cooldowns
	player.run_cards.changed.connect(player.sync_loadout)
	player.sync_loadout()
	player.run.bind_health(player.health, player.health.max_health)


## Test hook (scenarios): a run with these upgrade cards already found, picked up and sitting in the reserve.
func _debug_upgrade_run(found: Array) -> void:
	_debug_real_collection([])
	for id in found:
		Globals.profile.find_single_use(StringName(id), "SCN_%s" % id)
		player.run_cards.acquire(StringName(id))


## Test hook (scenarios): the full-deck menu opens for a found card, as if its pickup had been interacted with.
func _debug_offer_card(id: String) -> void:
	player.pending_card = StringName(id)
	player.ritual.open_replace()


## Test hook (scenarios): presses "Enviar à coleção" in the full-deck menu.
func _debug_press_collect() -> void:
	player.ritual._on_collect_pressed()


## Test hook (scenarios): hovers this card as if the pointer were over it (no unit = pointer left every card).
func debug_hover(unit: int) -> void:
	hover_unit = unit
	_place_all(true)
	_update_tooltip()


## number of card widgets on screen (state probe: must equal the deck size, never more)
var widget_count: int:
	get:
		return _widgets.size()


## The Control that shows `unit` (state probe for tests and scenarios).
func widget_of(unit: int) -> Control:
	return _widgets.get(unit)


func slot_panel(slot: int) -> Panel:
	return _slot_panels[slot]


# ---- pointer handling -----------------------------------------------------------------------------------------


func _on_root_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		on_pointer_moved(event.position)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				on_pointer_pressed(event.position)
			else:
				on_pointer_released(event.position)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_cancel_selection()


func on_pointer_pressed(point: Vector2) -> void:
	_press_unit = card_at(point)
	_press_pos = point
	if _press_unit >= 0:
		var widget := _widgets[_press_unit] as Control
		_drag_offset = widget.position + widget.size / 2.0 - point


func on_pointer_moved(point: Vector2) -> void:
	if dragging_unit >= 0:
		(_widgets[dragging_unit] as Control).position = point + _drag_offset - CardView.SIZE / 2.0
		_highlight_slots(target_at(point))
		return
	if _press_unit >= 0:
		if point.distance_to(_press_pos) > DRAG_START_PIXELS:
			_begin_drag(_press_unit)
		return
	var over := card_at(point)
	if over != hover_unit:
		hover_unit = over
		_place_all(true)
		_update_tooltip()


func on_pointer_released(point: Vector2) -> void:
	if dragging_unit >= 0:
		var unit := dragging_unit
		dragging_unit = -1
		_highlight_slots(TARGET_NONE)
		var target := target_at(point)
		# dropping a card where it already is = a cancelled transfer
		if target == TARGET_RESERVE and player.run_cards.equipped.find(unit) < 0:
			target = TARGET_NONE
		drop(unit, target)
	elif _press_unit >= 0:
		_click_card(_press_unit)
	else:
		var target := target_at(point)
		if target >= 0:
			click_slot(target)
		elif target == TARGET_RESERVE:
			click_reserve()
	_press_unit = -1


func _click_card(unit: int) -> void:
	var slot := player.run_cards.equipped.find(unit)
	if selected_unit >= 0 and selected_unit != unit and slot >= 0:
		click_slot(slot)  # a selected card + a click on an equipped one = put it there (replace / swap)
	else:
		click_unit(unit)


func _begin_drag(unit: int) -> void:
	dragging_unit = unit
	hover_unit = -1
	_update_tooltip()
	_play("pick", 1.2)
	var widget := _widgets[unit] as Control
	_kill_tween(unit)
	widget.z_index = 500
	# anticipation: a short squash before the card lifts and follows the pointer
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(widget, "scale", Vector2(0.94, 0.94), 0.05)
	tween.tween_property(widget, "scale", Vector2(1.18, 1.18), 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(widget, "rotation", 0.0, 0.1)
	_tweens[unit] = tween


func _cancel_selection() -> void:
	if selected_unit >= 0:
		selected_unit = -1
		_refresh()
		_place_all(true)


# ---- widgets, layout and feedback ----------------------------------------------------------------------------


func _on_cards_changed() -> void:
	if not is_open:
		return
	_sync_widgets()
	_refresh()
	_place_all(true)


## One widget per card unit of the deck: created for new units, freed for the ones that left.
func _sync_widgets() -> void:
	var owned := player.run_cards.owned
	for unit: int in _widgets.keys():
		if unit >= owned.size() or (_widgets[unit] as Control).get_meta("id") != owned[unit]:
			_kill_tween(unit)
			(_widgets[unit] as Control).queue_free()
			_widgets.erase(unit)
	for unit in owned.size():
		if not _widgets.has(unit):
			var card := CardView.build(owned[unit])
			card.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.name = "Card%d" % unit
			card.set_meta("id", owned[unit])
			_root.add_child(card)
			_widgets[unit] = card


func _on_resized() -> void:
	if is_open:
		_layout_static()
		_place_all(false)
		if collection_open:
			_layout_collection()


func _layout_static() -> void:
	var size := get_viewport().get_visible_rect().size
	_title.position = Vector2(size.x / 2.0 - 300.0, 8.0)
	_title.size = Vector2(600, 30)
	_title_divider.position = Vector2(size.x / 2.0 - _title_divider.size.x * 0.5, 42.0)
	capacity_label.position = Vector2(size.x - 190.0, 18.0)
	capacity_label.size = Vector2(170, 22)
	capacity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_reserve_hint.position = Vector2(size.x / 2.0 - 150.0, 52.0)
	_reserve_hint.size = Vector2(300, 18)
	var slots_y := size.y - CardView.SIZE.y - 96.0
	_table_frame.position = Vector2(24.0, 70.0)
	_table_frame.size = Vector2(size.x - 48.0, maxf(slots_y - 70.0 - 36.0, 120.0))
	var total := _slot_panels.size() * _slot_panels[0].size.x + (_slot_panels.size() - 1) * SLOT_GAP
	for slot in _slot_panels.size():
		_slot_panels[slot].position = Vector2(
			size.x / 2.0 - total / 2.0 + slot * (_slot_panels[0].size.x + SLOT_GAP), slots_y
		)
	_hand_frame.position = Vector2(size.x / 2.0 - total / 2.0 - 22.0, slots_y - 34.0)
	_hand_frame.size = Vector2(total + 44.0, _slot_panels[0].size.y + 78.0)
	_hand_title.position = Vector2(size.x / 2.0 - 150.0, slots_y - 28.0)
	_hand_title.size = Vector2(300, 20)
	_confirm.position = Vector2(size.x / 2.0 - 90.0, size.y - 46.0)
	collection_button.position = Vector2(20.0, 14.0)
	collection_label.position = Vector2(20.0, 46.0)
	collection_label.size = Vector2(260, 18)
	mode_button.position = Vector2(20.0, size.y - 38.0)


func _fan_center() -> Vector2:
	var size := get_viewport().get_visible_rect().size
	var area_top := 70.0
	var area_bottom := _slot_panels[0].position.y - 50.0
	return Vector2(size.x / 2.0, (area_top + area_bottom) / 2.0 + CardView.SIZE.y * 0.05)


func _fan_width() -> float:
	return get_viewport().get_visible_rect().size.x - 80.0


## Where a unit rests: {pos (top-left), rot, scale, z}
func home_of(unit: int) -> Dictionary:
	var cards := player.run_cards
	var slot := cards.equipped.find(unit)
	var pos := Vector2.ZERO
	var rot := 0.0
	var z := 0
	if slot >= 0:
		pos = _slot_panels[slot].position + (_slot_panels[slot].size - CardView.SIZE) / 2.0
		z = 20 + slot
	else:
		var reserve := cards.reserve_units()
		var index := reserve.find(unit)
		var fan := FanLayout.compute(reserve.size(), _fan_width(), CardView.SIZE.x)
		var spot: Dictionary = fan[index] if index >= 0 and index < fan.size() else {"x": 0.0, "y": 0.0, "rot": 0.0}
		pos = _fan_center() + Vector2(spot["x"], spot["y"]) - CardView.SIZE / 2.0
		rot = spot["rot"]
		z = index
	var scale := 1.0
	if unit == hover_unit and unit != dragging_unit:
		z = 300
		scale = HOVER_SCALE
		rot *= HOVER_TILT_KEEP
		if slot < 0:
			pos.y -= HOVER_LIFT
	if unit == selected_unit:
		z = maxi(z, 250)
		scale = maxf(scale, 1.1)
		if slot < 0:
			pos.y -= HOVER_LIFT * 0.6
	return {"pos": pos, "rot": rot, "scale": scale, "z": z}


func _place_all(animate: bool) -> void:
	for unit: int in _widgets:
		if unit == dragging_unit:
			continue
		var widget := _widgets[unit] as Control
		var home := home_of(unit)
		widget.z_index = home["z"]
		_kill_tween(unit)
		if not animate:
			widget.position = home["pos"]
			widget.rotation = home["rot"]
			widget.scale = Vector2.ONE * float(home["scale"])
			continue
		var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
		tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)  # a little overshoot on every settle
		tween.tween_property(widget, "position", home["pos"], 0.2)
		tween.tween_property(widget, "rotation", home["rot"], 0.2)
		tween.tween_property(widget, "scale", Vector2.ONE * float(home["scale"]), 0.16)
		_tweens[unit] = tween


## The opening: the cards leave from the bottom centre, one after the other, and settle with overshoot.
func _intro() -> void:
	var size := get_viewport().get_visible_rect().size
	var order := 0
	for unit: int in _widgets:
		var widget := _widgets[unit] as Control
		var home := home_of(unit)
		widget.position = Vector2(size.x / 2.0, size.y + 40.0) - CardView.SIZE / 2.0
		widget.rotation = 0.0
		widget.scale = Vector2.ONE * 0.6
		_kill_tween(unit)
		var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
		tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(widget, "position", home["pos"], 0.32).set_delay(order * 0.03)
		tween.tween_property(widget, "rotation", home["rot"], 0.32).set_delay(order * 0.03)
		tween.tween_property(widget, "scale", Vector2.ONE, 0.32).set_delay(order * 0.03)
		_tweens[unit] = tween
		order += 1


func _refresh() -> void:
	var cards := player.run_cards
	capacity_label.text = "Deck %d/%d" % [cards.owned.size(), cards.capacity]
	capacity_label.add_theme_color_override("font_color", RED if cards.is_full() else TEXT)
	_confirm.disabled = not cards.hand_has_shot()
	var real := Globals.start_mode == Globals.StartMode.REAL_COLLECTION
	collection_button.visible = real
	var owned := Globals.current_profile().collection_ids().size()
	var fresh := Globals.current_profile().new_cards().size()
	var marker := " ● %d nova(s)" % fresh if fresh > 0 else ""
	collection_button.text = "Coleção (%d)%s" % [owned, marker] if real else ""
	collection_label.visible = real
	collection_label.text = "Baralho da jornada · Mão equipada" if real else ""
	mode_button.text = "Modo: coleção real" if real else "Modo: baralho de teste"
	_reserve_hint.text = (
		last_message
		if last_message != ""
		else (
			"Cartas disponíveis"
			if not cards.reserve_units().is_empty()
			else "Nenhuma carta disponível: ganhe cartas explorando"
		)
	)
	for frame in _slot_frames:
		frame.hot = false
	for unit: int in _widgets:
		CardView.set_glow(_widgets[unit], unit == selected_unit)
		(_widgets[unit] as Control).scale = Vector2.ONE


func _highlight_slots(hot: int) -> void:
	for slot in _slot_frames.size():
		_slot_frames[slot].hot = slot == hot


## Fit feedback: the slot flashes gold and the card pops (the overshoot of the settle tween does the rest).
func _snap_feedback(slot: int) -> void:
	_slot_flash(slot, GOLD)
	var unit := player.run_cards.equipped[slot]
	if _widgets.has(unit):
		var widget := _widgets[unit] as Control
		widget.scale = Vector2.ONE * 1.3


func _slot_flash(slot: int, color: Color) -> void:
	if slot < 0 or slot >= _slot_panels.size():
		return
	var flash := ColorRect.new()
	flash.color = Color(color, 0.55)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.size = _slot_panels[slot].size
	flash.position = _slot_panels[slot].position
	_root.add_child(flash)
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(flash, "modulate:a", 0.0, 0.3)
	tween.tween_callback(flash.queue_free)


func _kill_tween(unit: int) -> void:
	var tween := _tweens.get(unit) as Tween
	if tween != null and tween.is_valid():
		tween.kill()
	_tweens.erase(unit)


func _say(text: String) -> void:
	last_message = text


## Tela de preparacao do baralho: pegar/encaixar/devolver/recusar = eventos de interface (pitch do chamador = variacao).
const SOUND_EVENTS := {"pick": &"ui.card_pick", "snap": &"ui.confirm", "return": &"ui.cancel", "deny": &"ui.unavailable"}


func _play(key: String, pitch := 1.0) -> void:
	if SOUND_EVENTS.has(key) and is_inside_tree():
		GlobalAudio.cue(SOUND_EVENTS[key], null, {"pitch": pitch})


# ---- tooltip ------------------------------------------------------------------------------------------------


func _build_tooltip() -> void:
	tooltip = PanelContainer.new()
	tooltip.name = "Tooltip"
	tooltip.visible = false
	tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip.z_index = 900
	tooltip.add_theme_stylebox_override("panel", CardView.box(Color(0.05, 0.05, 0.13, 0.96), GOLD, 2))
	_tooltip_label = _label("", 12)
	_tooltip_label.custom_minimum_size = Vector2(210, 0)
	_tooltip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tooltip.add_child(_tooltip_label)
	_root.add_child(tooltip)


## Tooltip text of a card: name, rules, damage or effect, mana cost and cooldown.
static func tooltip_text(id: StringName) -> String:
	var def := AbilityTuning.get_def(id)
	if def.kind == AbilityDef.Kind.UNLOCK:
		return "%s\n%s\n%s" % [def.display_name, def.description, def.effect_text()]
	var cooldown := ("%.2f" % def.cooldown).trim_suffix("0").trim_suffix(".0") if def.cooldown > 0.0 else "0"
	return (
		"%s\n%s\n%s\nMana %d · Recarga %s s"
		% [def.display_name, def.description, def.effect_text(), roundi(def.mana_cost), cooldown]
	)


func _update_tooltip() -> void:
	var unit := hover_unit
	if unit < 0 or dragging_unit >= 0 or not _widgets.has(unit):
		tooltip.visible = false
		return
	_tooltip_label.text = tooltip_text(player.run_cards.owned[unit])
	tooltip.visible = true
	tooltip.reset_size()
	var home := home_of(unit)
	var size := get_viewport().get_visible_rect().size
	var at: Vector2 = home["pos"] + Vector2(CardView.SIZE.x + 14.0, 0.0)
	if at.x + tooltip.size.x > size.x - 8.0:
		at.x = home["pos"].x - tooltip.size.x - 14.0
	var max_at := size - tooltip.size - Vector2(8, 8)
	tooltip.position = Vector2(clampf(at.x, 8.0, max_at.x), clampf(at.y, 8.0, max_at.y))


func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", TEXT)
	return label


func _unhandled_key_input(event: InputEvent) -> void:
	if is_open and event.is_action_pressed("ui_cancel"):
		if collection_open:
			close_collection()  # Esc closes the collection panel first; a second Esc dismisses the screen
		else:
			close(false)
		get_viewport().set_input_as_handled()
