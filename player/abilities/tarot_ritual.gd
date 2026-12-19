class_name TarotRitual
extends CanvasLayer
## M3.3/M3.4: the tarot draw. Opens with Q: the deck appears, is shuffled (300 ms), three cards are dealt (350 ms) and
## revealed (150 ms); the player picks one and the hand position it replaces. Rules live in RunCardState: this class
## only asks and animates. Timings are UI real time (tweens are compensated for the world's slow motion).
##
## While open the world runs at AbilityTuning.RITUAL_SLOW_MOTION (D-52, configurable through `slow_motion`;
## 1.0 = off). Mana, cooldowns and enemies follow the same scaled clock, so the menu gives no free regeneration,
## no cooldown reset and no invulnerability; the Player refuses attacks, abilities and dash while it is open.

signal opened
signal closed
signal draw_played(paid: bool)

enum Mode { DRAW, REPLACE }

const CARD_SIZE := UiTokens.CARD
const BORDER := UiTokens.LINE
const TEXT := UiTokens.PAPER
const GOLD := UiTokens.GOLD

var player: Player
## world time scale while open (the experimental 20 %); 1.0 disables the slow motion
var slow_motion := 1.0  # Sprint 10: the menu is the pause menu and really pauses the tree; 1.0 = no slow motion
var is_open := false
var mode := Mode.DRAW
var selected_option := -1
## true while the ritual animation plays (clicks are ignored; closing is still allowed)
var busy := false
## probes
var plays := 0
var swaps_done := 0
var last_message := ""
## probe: true when the last opening showed the SAME options the menu was closed with (reopening never renews them)
var reopened_same_options := false
## how a scene is started (tests replace it: they must never really change the scene)
var scene_changer: Callable = RestartConfirm.load_scene

var _root: Control
var _dim: ColorRect
var _flash: ColorRect
var _title: Label
var _message: Label
var _shuffle_button: ShuffleButton
var _close_button: Button
var _options_row: HBoxContainer
var _restart_confirm: RestartConfirm
var _table_frame: OrnatePanel
var _title_divider: OrnateDivider
var _hand_frame: OrnatePanel
var _options_frame: OrnatePanel
var _settings: PauseSettings
var _refuse_button: Button
var _collect_button: Button
var _deck: ReserveStack
var _deck_count: Label
var _compare: CardCompare
var _hand_title: Label
var _drop_note: Label
var _hover_option := -1
var _hot_slot := -1
var _option_nodes: Array[Control] = []
var _slot_frames: Array[Control] = []
var _hand_nodes: Array[Control] = []
var _grid_nodes: Array[Control] = []
var _options_at_close := ""
var _was_paused := false
var _previous_time_scale := 1.0
var _applied_scale := -1.0  # the scale this menu set (-1 = none)
## drag and drop of a revealed card (same interaction as the deck screen; click-click stays as the alternative)
var drag_option := -1
var drags_done := 0
var cancels_done := 0
var _press_option := -1
var _press_slot := -1
var _press_pos := Vector2.ZERO
var _drag_offset := Vector2.ZERO
var _hand_by_slot: Dictionary = {}  # hand position -> card node (empty positions have none)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # Sprint 10: keeps listening for Tab/Esc while the tree is paused
	layer = 10
	visible = false
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP  # the whole screen belongs to the menu: nothing leaks to combat
	add_child(_root)
	_root.gui_input.connect(_on_root_input)
	_dim = ColorRect.new()
	_dim.color = Color(0.0, 0.0, 0.06, 0.62)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dim)
	_root.theme = UiTokens.theme()
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # the kit is pixel art: no smoothing anywhere in the menu
	_table_frame = OrnatePanel.new()  # the table: draw area (pile + revealed cards + hint) and the hand on kit frames
	_table_frame.name = "TableFrame"
	_table_frame.kind = UiOrnament.Frame.NEBULA
	_root.add_child(_table_frame)
	_title_divider = OrnateDivider.new()
	_title_divider.name = "TitleDivider"
	_root.add_child(_title_divider)
	_hand_frame = OrnatePanel.new()
	_hand_frame.name = "HandFrame"
	_root.add_child(_hand_frame)
	_options_frame = OrnatePanel.new()
	_options_frame.name = "OptionsFrame"
	_root.add_child(_options_frame)
	_title = _label("", UiTokens.FONT_TITLE)
	_title.add_theme_color_override("font_color", UiTokens.GOLD)
	_title.name = "Title"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_title)
	_message = _label("", UiTokens.FONT_BODY)
	_message.name = "Message"
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_root.add_child(_message)
	_deck = ReserveStack.new()
	_deck.name = "Deck"
	_root.add_child(_deck)
	_deck_count = _label("", UiTokens.FONT_BODY)
	_deck_count.name = "DeckCount"
	_deck_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_deck_count)
	_compare = CardCompare.new()
	_compare.name = "Compare"
	_root.add_child(_compare)
	_hand_title = _label("MÃO DE COMBATE", UiTokens.FONT_BODY)
	_hand_title.name = "HandTitle"
	_hand_title.add_theme_color_override("font_color", UiTokens.GOLD)
	_root.add_child(_hand_title)
	_drop_note = _label("", UiTokens.FONT_BODY)
	_drop_note.name = "DropNote"
	_drop_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_drop_note.add_theme_color_override("font_color", UiTokens.GOLD)
	_root.add_child(_drop_note)
	for i in AbilityTuning.EQUIPPED_SLOTS:
		var frame := DropFrame.new()
		frame.name = "Slot%d" % (i + 1)
		frame.size = CARD_SIZE + Vector2(8, 8)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(frame)
		_slot_frames.append(frame)
	_shuffle_button = ShuffleButton.new()
	_shuffle_button.name = "ShuffleButton"
	_shuffle_button.cost = RunCardState.SHUFFLE_HP_COST
	_shuffle_button.pressed.connect(_on_shuffle_pressed)
	_root.add_child(_shuffle_button)
	_settings = PauseSettings.new()
	_settings.editor_visibility_changed.connect(func(open: bool) -> void: _root.visible = not open)
	_close_button = _button("Continuar (Tab)" if not TouchControls.wanted() else "Continuar", close)
	_close_button.add_theme_stylebox_override("normal", UiOrnament.button_style(UiOrnament.Btn.HOVER))  # the way out
	_close_button.add_theme_color_override("font_color", UiTokens.GOLD)
	_close_button.custom_minimum_size = Vector2(140, 44 if TouchControls.wanted() else 34)
	_close_button.name = "CloseButton"
	_build_pause_options()
	_refuse_button = _button("Recusar carta", _on_refuse_pressed)
	_refuse_button.name = "RefuseButton"
	_collect_button = _button("Enviar à coleção", _on_collect_pressed)
	_collect_button.name = "CollectButton"
	_restart_confirm = RestartConfirm.new()  # above everything of the menu: while it is open nothing else answers
	_restart_confirm.confirmed.connect(_on_restart_confirmed)
	_root.add_child(_restart_confirm)
	_root.add_child(_settings)  # above the table, below nothing of the menu but the restart question
	_flash = ColorRect.new()
	_flash.color = Color(1, 0.1, 0.15, 0.0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_flash)
	get_viewport().size_changed.connect(_layout)


## Tab (the old Q) or Esc closes the menu; opening is done by the Player (it can only receive input while unpaused).
func _input(event: InputEvent) -> void:
	if not is_open or not (event is InputEventKey or event is InputEventAction):
		return
	if not event.is_pressed() or (event is InputEventKey and event.echo):
		return
	if _settings.takes_input():  # the editor has its own Save / Cancel; Esc/Tab step out of the settings first
		if event.is_action_pressed("ui_draw_cards") or event.is_action_pressed("ui_pause"):
			_settings.back()
			get_viewport().set_input_as_handled()
		return
	if _restart_confirm.visible:  # Esc/Tab answer the question ("no") before they close the menu
		if event.is_action_pressed("ui_draw_cards") or event.is_action_pressed("ui_pause"):
			_restart_confirm.dismiss()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_draw_cards") or event.is_action_pressed("ui_pause"):
		if mode == Mode.REPLACE and player.pending_card != &"":
			return  # the replace question is answered with its own buttons (Esc there would silently refuse a card)
		close()
		get_viewport().set_input_as_handled()  # the same press must not reopen the menu through the Player


# ---- the essential options of the old pause menu, discreet, bottom-left -------------------------------------------


func _build_pause_options() -> void:
	_options_row = HBoxContainer.new()
	_options_row.name = "PauseOptions"
	_options_row.add_theme_constant_override("separation", 8)
	_root.add_child(_options_row)
	for entry: Array in [
		["Configurações", _on_settings_pressed],
		["Reiniciar", _on_restart_pressed],
		["Voltar ao Lobby", _on_lobby_pressed],
	]:
		var button := Button.new()
		button.text = entry[0]
		button.name = String(entry[0]).replace(" ", "")
		button.flat = false
		button.custom_minimum_size = Vector2(0, 40 if TouchControls.wanted() else 28)  # a thumb needs a real target
		button.add_theme_font_size_override("font_size", UiTokens.FONT_BODY)
		button.pressed.connect(entry[1])
		_options_row.add_child(button)


func _on_settings_pressed() -> void:
	_settings.player = player
	_settings.open()
	GlobalAudio.cue(&"ui.confirm")


func _on_restart_pressed() -> void:
	GlobalAudio.cue(&"ui.confirm")
	_restart_confirm.ask()


## Confirmed: a NEW run (life, mana, cards, encounters from scratch) and the current scene starts over.
func _on_restart_confirmed() -> void:
	close()
	RestartConfirm.restart(get_tree().current_scene, scene_changer)


func _on_lobby_pressed() -> void:
	close()
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	Globals.next_scence_path = "res://levels/lobby.tscn"
	get_tree().change_scene_to_packed(Globals.loading_screen)


func _exit_tree() -> void:
	if Player.reparenting:
		return
	# a scene change (or freeing the Player) with the menu open must never leave the game slowed down, and the
	# persisted Player must not come back "open"
	close()
	_restore_time()


# ---- open / close --------------------------------------------------------------------------------------------


func toggle() -> void:
	if is_open:
		close()
	else:
		open()


func open() -> void:
	if is_open or player == null or player.is_dying:
		return
	mode = Mode.DRAW
	_enter()
	var created: bool = player.run_cards.open_draw()["created"]
	reopened_same_options = not created and _options_at_close != "" and _options_at_close == _options_key()
	if created:
		_play_ritual(false)
	else:
		_show_table(false)


## Full inventory: the picked-up card (player.pending_card) asks which card to replace, or to be refused.
func open_replace() -> void:
	if is_open and mode == Mode.REPLACE:
		return
	mode = Mode.REPLACE
	if not is_open:
		_enter()
	_show_replace()


func close() -> void:
	if not is_open:
		return
	if mode == Mode.REPLACE and player.pending_card != &"":
		last_message = "carta recusada"
		player.pending_card = &""  # closing the replace menu refuses the card
		player.finish_pending_pickup(false)  # a world pickup stays where it was (nothing is lost)
	_options_at_close = _options_key()
	_settings.close()
	_restart_confirm.visible = false
	GlobalAudio.cue(&"ui.inventory_close")
	is_open = false
	busy = false
	visible = false
	_restore_time()
	if get_tree() != null:
		get_tree().paused = _was_paused
	closed.emit()


func _options_key() -> String:
	var parts: Array[String] = []
	for id in player.run_cards.option_ids():
		parts.append(String(id))
	return "-".join(parts)


func _enter() -> void:
	GlobalAudio.cue(&"ui.inventory_open")
	is_open = true
	visible = true
	_was_paused = get_tree().paused
	get_tree().paused = true  # gameplay (player, enemies, projectiles, timers) really stops while the menu is open
	selected_option = -1
	last_message = ""
	_slow_time()
	_layout()
	opened.emit()


func _slow_time() -> void:
	if slow_motion < 1.0 and _applied_scale < 0.0:
		_previous_time_scale = Engine.time_scale
		_applied_scale = clampf(slow_motion, 0.05, 1.0)
		Engine.time_scale = _applied_scale


## Gives back exactly the scale found at opening, and only if nobody else changed it meanwhile.
func _restore_time() -> void:
	if _applied_scale >= 0.0:
		if is_equal_approx(Engine.time_scale, _applied_scale):
			Engine.time_scale = _previous_time_scale
		_applied_scale = -1.0


## A tween that runs in UI real time even while the world is slowed.
func _ui_tween() -> Tween:
	var tween := create_tween()
	tween.set_speed_scale(1.0 / maxf(Engine.time_scale, 0.05))
	return tween


# ---- layout & cards -----------------------------------------------------------------------------------------


func _center() -> Vector2:
	return get_viewport().get_visible_rect().size / 2.0


## Sprint 09B composition: the three revealed cards are the visual centre of the screen: a row of 3 cards and 2 equal
## gaps centred on the WHOLE viewport. The pile (left) and the compare panel (right) hang off the same centre line
## and never move the row: opening the panel changes nothing here.
const ROW_GAP := 24.0
const ROW_WIDTH := 3.0 * CARD_SIZE.x + 2.0 * ROW_GAP
## the compare panel width (CardCompare) and the margins used by the side columns
const PANEL_WIDTH := 364.0
const SIDE_MARGIN := 16.0


## Revealed cards: three in a row, centred horizontally on the screen.
func option_position(i: int) -> Vector2:
	return _center() + Vector2(-ROW_WIDTH / 2.0 + (CARD_SIZE.x + ROW_GAP) * i, -184)


## Hand positions: three, under the revealed cards, with the same centring and spacing.
func hand_position(i: int) -> Vector2:
	return _center() + Vector2(-ROW_WIDTH / 2.0 + (CARD_SIZE.x + ROW_GAP) * i, 96)


## The pile node sits at the left of the row (mirror of the compare panel); its BOTTOM card is fixed (the top one
## rises with the reserve). It keeps the screen margin on narrow viewports.
func _pile_position() -> Vector2:
	var c := _center()
	return Vector2(maxf(c.x - 300.0, SIDE_MARGIN + 20.0), c.y - 190.0)


## The compare panel: right of the row, mirror of the pile, never past the right margin.
func _panel_position() -> Vector2:
	var c := _center()
	return Vector2(minf(c.x + 200.0, c.x * 2.0 - PANEL_WIDTH - SIDE_MARGIN), c.y - 208.0)


## Where a card dealt from the pile starts: the TOP card of the pile (top-left corner, root coordinates).
func deck_position() -> Vector2:
	return _deck.position + _deck.top_offset() + Vector2(roundf(ReserveStack.MAX_LAYERS / 2.0), 0.0)


func _layout() -> void:
	if _root == null:
		return
	var c := _center()
	_title.position = Vector2(c.x - 300, 22)
	_title.size = Vector2(600, 32)
	_title_divider.position = Vector2(c.x - _title_divider.size.x * 0.5, 58)
	var row_top := option_position(0).y
	_message.position = Vector2(c.x - 190, row_top + CARD_SIZE.y + 6.0)  # under the revealed cards, inside the table
	_message.size = Vector2(380, 44)
	var table_left := _pile_position().x - 28.0
	_table_frame.position = Vector2(table_left, row_top - 36.0)
	_table_frame.size = Vector2(c.x + ROW_WIDTH / 2.0 + 28.0 - table_left, c.y + 34.0 - (row_top - 36.0))
	_deck.position = _pile_position()
	_deck_count.position = _pile_position() + Vector2(-20, 168)
	_deck_count.size = Vector2(ReserveStack.FACE.x + 56, 44)
	_compare.position = _panel_position()
	_compare.size = Vector2(PANEL_WIDTH, 0)
	_hand_title.position = Vector2(c.x - ROW_WIDTH / 2.0, c.y + 46.0)  # entre as reveladas e os numeros das teclas
	_hand_title.size = Vector2(ROW_WIDTH, 22)
	_hand_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_drop_note.position = c + Vector2(-340, 232)
	_drop_note.size = Vector2(680, 24)
	for i in _slot_frames.size():
		_slot_frames[i].position = hand_position(i) - Vector2(4, 4)
	# the shuffle button belongs to the pile column: centred under the pile and its count
	_shuffle_button.position = Vector2(_pile_position().x + (ReserveStack.FACE.x - ShuffleButton.SIZE.x) / 2.0, c.y + 34.0)
	_close_button.position = Vector2(c.x * 2.0 - 48.0 - 140.0, 24)
	var row_size := _options_row.get_combined_minimum_size()
	_options_row.position = Vector2(28, c.y * 2.0 - 26.0 - row_size.y)
	_options_frame.position = _options_row.position - Vector2(12, 10)
	_options_frame.size = row_size + Vector2(24, 20)
	var first := hand_position(0)  # the frame under the combat hand, title included
	_hand_frame.position = first - Vector2(18, 44)
	_hand_frame.size = Vector2(ROW_WIDTH + 36.0, CARD_SIZE.y + 62.0)
	_refuse_button.position = Vector2(c.x + (25.0 if _collect_button.visible else -70.0), c.y + 220)
	_collect_button.position = Vector2(c.x - 165, c.y + 220)


func _label(text: String, size: int) -> Label:
	var label := UiTokens.label(text, size, UiTokens.PAPER)
	return label


func _button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(140, 30)
	button.pressed.connect(callback)
	_root.add_child(button)
	return button


func _box(fill: Color, border: Color, width := 2) -> StyleBoxFlat:
	return UiTokens.box(fill, border, width)


## A face-down card (the approved ornamental back, nearest); pivots on its centre so it can flip.
func _make_back() -> Control:
	var back := TextureRect.new()
	back.texture = UiTokens.face_back()
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode = TextureRect.STRETCH_SCALE
	back.size = CARD_SIZE
	back.pivot_offset = CARD_SIZE / 2.0
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return back


func _make_card(id: StringName, click := Callable()) -> Control:
	return CardView.build(id, click)


func _clear(nodes: Array[Control]) -> void:
	for n in nodes:
		if is_instance_valid(n):
			n.name = "Discarded"  # frees the name now: the rebuilt cards keep their own (Option0, ...)
			n.queue_free()
	nodes.clear()


func _set_glow(card: Control, on: bool) -> void:
	CardView.set_glow(card, on)
	var widget := card as CardWidget
	if widget != null:
		widget.lift_to(-UiTokens.LIFT if on else 0.0)


# ---- the table (options + hand) ----------------------------------------------------------------------------


func _draw_mode_ui() -> void:
	_clear(_grid_nodes)
	_deck.visible = true
	_deck_count.visible = true
	_hand_title.visible = true
	_hand_frame.visible = true
	_table_frame.visible = true
	for f in _slot_frames:
		f.visible = true
	_shuffle_button.visible = true
	_close_button.visible = true
	_options_row.visible = true
	_options_frame.visible = true
	_refuse_button.visible = false
	_collect_button.visible = false
	_title.text = "PAUSA · TIRAGEM DE TARÔ"


func _refresh_hand() -> void:
	_clear(_hand_nodes)
	_hand_by_slot.clear()
	var ids := player.run_cards.equipped_ids()
	for i in AbilityTuning.EQUIPPED_SLOTS:
		if ids[i] == &"":
			continue
		var card := _make_card(ids[i])  # pointer input is routed by the table (_on_root_input)
		card.position = hand_position(i)
		(card as CardWidget).set_key_text(str(i + 1))
		_root.add_child(card)
		_hand_nodes.append(card)
		_hand_by_slot[i] = card
	_update_state_text()


func _refresh_options(face_up: bool) -> void:
	_clear(_option_nodes)
	var ids := player.run_cards.option_ids()
	for i in ids.size():
		var card := _make_card(ids[i]) if face_up else _make_back()
		card.name = "Option%d" % i
		card.position = option_position(i)
		_root.add_child(card)
		_option_nodes.append(card)


func _show_table(animate: bool) -> void:
	_draw_mode_ui()
	_refresh_hand()
	_refresh_options(true)
	if animate:  # reopening: the SAME options, a quick fade-in, no new roll
		for c in _option_nodes:
			c.modulate.a = 0.0
			_ui_tween().tween_property(c, "modulate:a", 1.0, 0.12)


func _update_state_text() -> void:
	var rc := player.run_cards
	_shuffle_button.refresh(player.health.current_health, busy)
	_update_pile()
	if mode == Mode.DRAW:
		var tail := ""  # the inventory count lives in the HUD badge
		var hint := "Arraste uma carta para a mão (ou clique na carta e no espaço)"
		if rc.option_ids().is_empty():
			hint = "Sem cartas na reserva para tirar"
		_message.text = hint + tail
	_title.text = "PAUSA · TIRAGEM DE TARÔ" if mode == Mode.DRAW else "INVENTÁRIO CHEIO"


## The pile and its exact count: the thickness follows the reserve (capped), the number below it is always exact.
func _update_pile() -> void:
	var n := player.run_cards.reserve_units().size()
	_deck.count = n
	if n == 0:
		_deck_count.text = "Reserva vazia"
	else:
		_deck_count.text = "%d %s\nna reserva" % [n, "carta" if n == 1 else "cartas"]
	_deck_count.add_theme_color_override("font_color", UiTokens.MUTED if n == 0 else UiTokens.PAPER)


## The comparison panel follows the pointer: the card in hand/selected/hovered vs the hand card under the pointer.
func _update_compare() -> void:
	var option := drag_option if drag_option >= 0 else (selected_option if selected_option >= 0 else _hover_option)
	if mode != Mode.DRAW or busy or option < 0 or option >= player.run_cards.draw.options.size():
		_compare.visible = false
		_drop_note.text = ""
		return
	var ids := player.run_cards.option_ids()
	var def := AbilityTuning.get_def(ids[option])
	var versus: AbilityDef = null
	var slot_label := ""
	_drop_note.text = ""
	if _hot_slot >= 0:
		var hand := player.run_cards.equipped_ids()
		slot_label = "espaço %d" % (_hot_slot + 1)
		if hand[_hot_slot] != &"":
			versus = AbilityTuning.get_def(hand[_hot_slot])
			_drop_note.text = "soltar: %s volta à reserva" % versus.display_name
		else:
			slot_label += " (vazio)"
			_drop_note.text = "soltar: ocupa o espaço livre"
	_compare.show_card(def, versus, slot_label)


func _on_option_clicked(i: int) -> void:
	if busy or mode != Mode.DRAW:
		return
	if selected_option >= 0 and selected_option < _option_nodes.size():
		_set_glow(_option_nodes[selected_option], false)
	selected_option = i if selected_option != i else -1
	if selected_option >= 0:
		_set_glow(_option_nodes[i], true)
		_message.text = "Agora clique no espaço da mão (1, 2 ou 3) que ela vai ocupar"
	_update_compare()


func _on_slot_clicked(slot: int) -> void:
	if busy or mode != Mode.DRAW or selected_option < 0:
		return
	_swap_into(selected_option, slot)


## The one place where a revealed card enters the hand (click-click and drag and drop share it). false = refused,
## nothing changed. The rule itself is RunCardState.swap: a permutation of the same visible cards.
func _swap_into(option: int, slot: int) -> bool:
	var moving := _option_nodes[option]
	var target := hand_position(slot)
	var old_hand: Control = _hand_by_slot.get(slot)
	var swap_result := player.run_cards.swap(option, slot)
	if swap_result == RunCardState.Result.NO_SHOT:
		last_message = "a mão precisa de uma carta de tiro"
		_play("sacrifice")
		_message.text = last_message
		return false
	if swap_result != RunCardState.Result.OK:
		return false
	swaps_done += 1
	selected_option = -1
	busy = true
	# transfer-to-hand: the chosen card flies into the slot with an overshoot, the old hand card takes its place
	var tween := _ui_tween()
	tween.set_parallel(true)
	tween.tween_property(moving, "position", target, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(moving, "scale", Vector2.ONE * 1.18, 0.11).set_ease(Tween.EASE_OUT)
	if old_hand:
		tween.tween_property(old_hand, "position", option_position(option), 0.22).set_trans(Tween.TRANS_BACK).set_ease(
			Tween.EASE_OUT
		)
	tween.chain().tween_property(moving, "scale", Vector2.ONE, 0.1)
	tween.finished.connect(
		func() -> void:
			busy = false
			_hot_slot = -1
			_hover_option = -1
			_burst(target + CARD_SIZE / 2.0, GOLD, 10)
			_play("reveal")
			_refresh_hand()
			_refresh_options(true)
			_update_compare()
	)
	return true


# ---- drag and drop -------------------------------------------------------------------------------------------


func _on_root_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		on_pointer_moved(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			on_pointer_pressed(event.position)
		else:
			on_pointer_released(event.position)


## Index of the revealed card under `point` (-1 = none).
func option_at(point: Vector2) -> int:
	for i in _option_nodes.size():
		if Rect2(_option_nodes[i].position, CARD_SIZE).has_point(point):
			return i
	return -1


## Hand position (0-based) under `point`: its frame, empty or not (-1 = none).
func slot_at(point: Vector2) -> int:
	for i in AbilityTuning.EQUIPPED_SLOTS:
		if Rect2(hand_position(i) - Vector2(4, 4), CARD_SIZE + Vector2(8, 8)).grow(6.0).has_point(point):
			return i
	return -1


func on_pointer_pressed(point: Vector2) -> void:
	_press_option = -1
	_press_slot = -1
	if busy or mode != Mode.DRAW:
		return
	_press_pos = point
	_press_option = option_at(point)
	if _press_option >= 0:
		_drag_offset = _option_nodes[_press_option].position + CARD_SIZE / 2.0 - point
	else:
		_press_slot = slot_at(point)


func on_pointer_moved(point: Vector2) -> void:
	if drag_option >= 0:
		_option_nodes[drag_option].position = point + _drag_offset - CARD_SIZE / 2.0
		_hot_slot = slot_at(point)
		_highlight_slot(_hot_slot)
		_update_compare()
	elif _press_option >= 0 and point.distance_to(_press_pos) > 6.0:
		drag_option = _press_option
		var card := _option_nodes[drag_option]
		card.z_index = 60
		_set_hover(-1)
		_play("deal")
		var tween := _ui_tween()  # anticipation: a short squash, then the card lifts
		tween.tween_property(card, "scale", Vector2.ONE * 0.94, 0.05)
		tween.tween_property(card, "scale", Vector2.ONE * 1.18, 0.1).set_trans(Tween.TRANS_BACK).set_ease(
			Tween.EASE_OUT
		)

	else:
		_update_hover(point)


## Hover: the revealed card under the pointer rises and shows its numbers; with a card selected, the hand space under
## the pointer becomes the comparison target.
func _update_hover(point: Vector2) -> void:
	if busy or mode != Mode.DRAW:
		return
	_set_hover(option_at(point))
	var slot := slot_at(point) if selected_option >= 0 else -1
	if slot != _hot_slot:
		_hot_slot = slot
		_highlight_slot(slot)
	_update_compare()


func _set_hover(option: int) -> void:
	if option == _hover_option:
		return
	var old := _hover_option
	_hover_option = option
	if old >= 0 and old < _option_nodes.size() and old != selected_option and old != drag_option:
		(_option_nodes[old] as CardWidget).lift_to(0.0)
	if option >= 0 and option < _option_nodes.size() and option != selected_option:
		(_option_nodes[option] as CardWidget).lift_to(-CardWidget.HOVER_LIFT)


func on_pointer_released(point: Vector2) -> void:
	if drag_option >= 0:
		var option := drag_option
		drag_option = -1
		_hot_slot = -1
		_highlight_slot(-1)
		var slot := slot_at(point)
		var ok := slot >= 0 and _swap_into(option, slot)
		if ok:
			drags_done += 1
		else:
			_return_option(option, slot >= 0)
	elif _press_option >= 0:
		_on_option_clicked(_press_option)
	elif _press_slot >= 0:
		_on_slot_clicked(_press_slot)
	_press_option = -1
	_press_slot = -1


## A cancelled / refused transfer: the card glides back to its place on the table with a little overshoot.
func _return_option(option: int, refused: bool) -> void:
	cancels_done += 1
	if not refused:
		last_message = "transferência cancelada"
		_message.text = "Transferência cancelada"
	var card := _option_nodes[option]
	card.z_index = 0
	var tween := _ui_tween().set_parallel(true)
	tween.tween_property(card, "position", option_position(option), 0.22).set_trans(Tween.TRANS_BACK)
	tween.tween_property(card, "scale", Vector2.ONE, 0.15)
	if selected_option >= 0 and selected_option < _option_nodes.size():
		_set_glow(_option_nodes[selected_option], false)
	selected_option = -1
	_hot_slot = -1
	_update_compare()


## The hand space a card would land on: a dashed gold frame (a shape, not only a colour).
func _highlight_slot(hot: int) -> void:
	for i in _slot_frames.size():
		(_slot_frames[i] as DropFrame).hot = i == hot


# ---- shuffle / the ritual -----------------------------------------------------------------------------------


func _on_shuffle_pressed() -> void:
	if busy or mode != Mode.DRAW:
		return
	var result := player.run_cards.shuffle(player.health.current_health)
	if result["result"] != RunCardState.Result.OK:
		_message.text = "Embaralhar bloqueado: resta 1 de vida"  # nothing was spent, nothing changed
		last_message = "blocked"
		_shake(_shuffle_button)
		return
	player.health.loss_reason = &"sacrifice"
	player.health.decrease_health(result["cost"])
	player.health.loss_reason = &"damage"
	RunTelemetry.shuffled()
	player._on_hit()
	_sacrifice_feedback()
	selected_option = -1
	_play_ritual(true)


func _sacrifice_feedback() -> void:
	_play("sacrifice")
	_flash.color = Color(1, 0.1, 0.15, 0.38)
	_ui_tween().tween_property(_flash, "color:a", 0.0, 0.3)
	_shake(_title)
	_message.text = "−1 vida"


func _shake(node: Control) -> void:
	var origin := node.position
	var tween := _ui_tween()
	for dx: float in [8.0, -8.0, 5.0, -3.0, 0.0]:
		tween.tween_property(node, "position:x", origin.x + dx, 0.04)


## shuffle 300 ms -> deal 350 ms -> reveal 150 ms. The result is already decided in RunCardState: this only shows it.
func _play_ritual(paid: bool) -> void:
	_draw_mode_ui()
	_refresh_hand()
	_clear(_option_nodes)
	plays += 1
	busy = true
	var ids := player.run_cards.option_ids()
	var backs: Array[Control] = []
	for i in ids.size():
		var back := _make_back()
		back.position = deck_position()
		_root.add_child(back)
		backs.append(back)
		_option_nodes.append(back)
	var t_shuffle := AbilityTuning.RITUAL_SHUFFLE
	var t_deal := AbilityTuning.RITUAL_DEAL
	var t_reveal := AbilityTuning.RITUAL_REVEAL
	_play("shuffle")
	var tween := _ui_tween()
	# 1. SHUFFLE: the pile riffles (layers slide apart and interleave), no scaling of pixel art
	_deck.agitate(t_shuffle)
	tween.tween_interval(t_shuffle)
	tween.tween_callback(_play.bind("deal"))
	tween.tween_callback(_burst.bind(deck_position() + CARD_SIZE / 2.0, BORDER, 8))
	# 2. DEAL: each card flies out with overshoot, staggered inside the 350 ms
	var fly := t_deal * 0.6
	var stagger := (t_deal - fly) / maxf(float(ids.size() - 1), 1.0)
	var deal := tween.chain().set_parallel(true)
	for i in backs.size():
		(
			deal
			. tween_property(backs[i], "position", option_position(i), fly)
			. set_delay(stagger * i)
			. set_trans(Tween.TRANS_BACK)
			. set_ease(Tween.EASE_OUT)
		)
		deal.tween_property(backs[i], "rotation_degrees", 0.0, fly).from(-14.0 + 14.0 * i).set_delay(stagger * i)
	# 3. REVEAL: flip (scale.x to 0 and back) with a flash and a burst in the element colour
	var reveal := tween.chain().set_parallel(false)
	reveal.tween_callback(_play.bind("reveal"))
	for i in backs.size():
		reveal.tween_callback(_flip.bind(i, t_reveal * 0.5))
	reveal.tween_interval(t_reveal)
	reveal.tween_callback(_ritual_done.bind(paid))
	if ids.is_empty():
		_message.text = "Sem cartas na reserva para tirar"


func _flip(i: int, half: float) -> void:
	if i >= _option_nodes.size():
		return
	var back := _option_nodes[i]
	var ids := player.run_cards.option_ids()
	var tween := _ui_tween()
	tween.tween_property(back, "scale:x", 0.0, half)
	tween.tween_callback(
		func() -> void:
			if not is_instance_valid(back) or i >= ids.size():
				return
			var face := _make_card(ids[i])
			face.position = back.position
			face.scale.x = 0.0
			_root.add_child(face)
			back.queue_free()
			if i < _option_nodes.size():
				_option_nodes[i] = face
			_ui_tween().tween_property(face, "scale:x", 1.0, half).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_burst(face.position + CARD_SIZE / 2.0, CombatFx.element_color(AbilityTuning.get_def(ids[i]).element), 12)
	)


func _ritual_done(paid: bool) -> void:
	busy = false
	_refresh_options(true)
	_update_state_text()
	draw_played.emit(paid)


# ---- replace-or-refuse (full inventory) ---------------------------------------------------------------------


func _show_replace() -> void:
	_clear(_hand_nodes)
	_clear(_option_nodes)
	_clear(_grid_nodes)
	_deck.visible = false
	_deck_count.visible = false
	_hand_title.visible = false
	_hand_frame.visible = false
	_table_frame.visible = false
	_compare.visible = false
	_drop_note.text = ""
	for f in _slot_frames:
		f.visible = false
	_shuffle_button.visible = false
	_close_button.visible = false
	_options_row.visible = false
	_options_frame.visible = false
	_settings.visible = false
	_settings.close()
	_refuse_button.visible = true
	var can_collect := PickupResolver.can_send_to_collection(player.pending_card, Globals.current_profile())
	_collect_button.visible = can_collect
	_refuse_button.position.x = _center().x + (25.0 if can_collect else -70.0)
	_title.text = "INVENTÁRIO CHEIO"
	var incoming := AbilityTuning.get_def(player.pending_card)
	var choices := "Clique numa carta para SUBSTITUÍ-LA (ela sai desta jornada)"
	if can_collect:
		choices += ",\nenvie a nova à coleção (o baralho não muda) ou recuse."
	else:
		choices += " ou recuse."
	_message.text = "Nova carta: %s. %s" % [incoming.display_name, choices]
	var rc := player.run_cards
	var cols := 6
	for unit in rc.owned.size():
		var card := _make_card(rc.owned[unit], _on_replace_clicked.bind(unit))
		var cell := Vector2(unit % cols, unit / cols)
		card.position = _center() + Vector2(-300 + cell.x * 100, -170 + cell.y * 160)
		if rc.equipped.has(unit):
			(card as CardWidget).set_selected(true)  # in the hand: gold brackets (no lift in the grid)
		_root.add_child(card)
		_grid_nodes.append(card)


func _on_replace_clicked(unit: int) -> void:
	if mode != Mode.REPLACE or player.pending_card == &"":
		return
	var id := player.pending_card
	if player.run_cards.replace_unit(unit, id) == RunCardState.Result.OK:
		player.pending_card = &""
		player.finish_pending_pickup(true)
		last_message = "replaced"
		_burst(_center(), GOLD, 14)
		close()


func _on_collect_pressed() -> void:
	if mode != Mode.REPLACE or not player.send_pending_to_collection():
		return
	last_message = "sent to collection"
	_burst(_center(), GOLD, 14)
	close()


func _on_refuse_pressed() -> void:
	close()  # close() refuses the pending card


# ---- juice ----------------------------------------------------------------------------------------------------


func _burst(pos: Vector2, color: Color, amount: int) -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = 0.45
	p.direction = Vector2.UP
	p.spread = 180.0
	p.gravity = Vector2(0, 90)
	p.initial_velocity_min = 40.0
	p.initial_velocity_max = 110.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.0
	p.color = color
	p.speed_scale = 1.0 / maxf(Engine.time_scale, 0.05)  # UI real time
	p.position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)
	_root.add_child(p)


## Sons do inventario/mesa de cartas: sempre eventos (audio/events); o inventario e o menu de pausa,
## entao toca com a arvore pausada.
const SOUND_EVENTS := {"shuffle": &"card.shuffle", "deal": &"ui.card_pick"}


func _play(key: String) -> void:
	if SOUND_EVENTS.has(key):
		GlobalAudio.cue(SOUND_EVENTS[key])
