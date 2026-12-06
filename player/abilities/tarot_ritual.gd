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

const CARD_SIZE := Vector2(84, 118)
const BACK_COLOR := Color(0.16, 0.1, 0.38)
const PANEL := Color(0.07, 0.07, 0.16, 0.96)
const BORDER := Color(0.45, 0.38, 0.85)
const TEXT := Color(0.92, 0.9, 1.0)
const GOLD := Color(1.0, 0.85, 0.45)
const SOUND_SHUFFLE := preload("res://assets/sounds/vanishing.mp3")
const SOUND_DEAL := preload("res://assets/sounds/pulling-a-lever.mp3")
const SOUND_REVEAL := preload("res://assets/sounds/powerupupgrade.mp3")
const SOUND_SACRIFICE := preload("res://assets/sounds/hit.mp3")

var player: Player
## world time scale while open (the experimental 20 %); 1.0 disables the slow motion
var slow_motion := AbilityTuning.RITUAL_SLOW_MOTION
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

var _root: Control
var _dim: ColorRect
var _flash: ColorRect
var _title: Label
var _message: Label
var _shuffle_button: Button
var _close_button: Button
var _refuse_button: Button
var _collect_button: Button
var _deck: Control
var _option_nodes: Array[Control] = []
var _slot_frames: Array[Control] = []
var _hand_nodes: Array[Control] = []
var _grid_nodes: Array[Control] = []
var _options_at_close := ""
var _previous_time_scale := 1.0
var _applied_scale := -1.0  # the scale this menu set (-1 = none)
var _sounds := {}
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
	_title = _label("", 18)
	_title.name = "Title"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_title)
	_message = _label("", 13)
	_message.name = "Message"
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_message)
	_deck = _make_back()
	_deck.name = "Deck"
	_root.add_child(_deck)
	for i in AbilityTuning.EQUIPPED_SLOTS:
		var frame := Panel.new()
		frame.name = "Slot%d" % (i + 1)
		frame.size = CARD_SIZE + Vector2(8, 8)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_theme_stylebox_override("panel", _box(Color(0.03, 0.03, 0.1, 0.8), BORDER.darkened(0.2), 2))
		var key := _label(str(i + 1), 12)
		key.position = Vector2(5, 2)
		frame.add_child(key)
		_root.add_child(frame)
		_slot_frames.append(frame)
	_shuffle_button = _button("Embaralhar  (−1 vida)", _on_shuffle_pressed)
	_shuffle_button.name = "ShuffleButton"
	_close_button = _button("Fechar  (Q)", close)
	_close_button.name = "CloseButton"
	_refuse_button = _button("Recusar carta", _on_refuse_pressed)
	_refuse_button.name = "RefuseButton"
	_collect_button = _button("Enviar à coleção", _on_collect_pressed)
	_collect_button.name = "CollectButton"
	_flash = ColorRect.new()
	_flash.color = Color(1, 0.1, 0.15, 0.0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_flash)
	for key: String in ["shuffle", "deal", "reveal", "sacrifice"]:
		var sound := AudioStreamPlayer.new()
		sound.stream = {
			"shuffle": SOUND_SHUFFLE, "deal": SOUND_DEAL, "reveal": SOUND_REVEAL, "sacrifice": SOUND_SACRIFICE
		}[key]
		sound.volume_db = -6.0
		add_child(sound)
		_sounds[key] = sound
	get_viewport().size_changed.connect(_layout)


func _exit_tree() -> void:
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
	is_open = false
	busy = false
	visible = false
	_restore_time()
	closed.emit()


func _options_key() -> String:
	var parts: Array[String] = []
	for id in player.run_cards.option_ids():
		parts.append(String(id))
	return "-".join(parts)


func _enter() -> void:
	is_open = true
	visible = true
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
	return get_viewport().get_visible_rect().size / 2.0 + Vector2(0, -30)  # clear of the bottom HUD


func option_position(i: int) -> Vector2:
	return _center() + Vector2(-100 + 100 * i, -52) - CARD_SIZE / 2.0 + Vector2(40, 0)


func hand_position(i: int) -> Vector2:
	return _center() + Vector2(-100 + 100 * i, 96) - CARD_SIZE / 2.0 + Vector2(40, 0)


func deck_position() -> Vector2:
	return _center() + Vector2(-210, -52) - CARD_SIZE / 2.0


func _layout() -> void:
	if _root == null:
		return
	var c := _center()
	_title.position = Vector2(c.x - 200, c.y - 150)
	_title.size = Vector2(400, 24)
	_message.position = Vector2(c.x - 340, c.y - 124)
	_message.size = Vector2(680, 36)
	_deck.position = deck_position()
	for i in _slot_frames.size():
		_slot_frames[i].position = hand_position(i) - Vector2(4, 4)
	_shuffle_button.position = Vector2(c.x - 165, c.y + 170)
	_close_button.position = Vector2(c.x + 25, c.y + 170)
	_refuse_button.position = Vector2(c.x + (25.0 if _collect_button.visible else -70.0), c.y + 170)
	_collect_button.position = Vector2(c.x - 165, c.y + 170)


func _label(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", TEXT)
	return label


func _button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(140, 30)
	button.pressed.connect(callback)
	_root.add_child(button)
	return button


func _box(fill: Color, border: Color, width := 2) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(5)
	return box


func _make_back() -> Control:
	var card := Control.new()
	card.size = CARD_SIZE
	card.pivot_offset = CARD_SIZE / 2.0
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := Panel.new()
	panel.size = CARD_SIZE
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _box(BACK_COLOR, GOLD.darkened(0.2), 2))
	card.add_child(panel)
	var star := _label("✦", 30)
	star.position = Vector2(0, 38)
	star.size = Vector2(CARD_SIZE.x, 40)
	star.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	star.add_theme_color_override("font_color", GOLD)
	card.add_child(star)
	return card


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


# ---- the table (options + hand) ----------------------------------------------------------------------------


func _draw_mode_ui() -> void:
	_clear(_grid_nodes)
	_deck.visible = true
	for f in _slot_frames:
		f.visible = true
	_shuffle_button.visible = true
	_close_button.visible = true
	_refuse_button.visible = false
	_collect_button.visible = false
	_title.text = "Tiragem de tarô"


func _refresh_hand() -> void:
	_clear(_hand_nodes)
	_hand_by_slot.clear()
	var ids := player.run_cards.equipped_ids()
	for i in AbilityTuning.EQUIPPED_SLOTS:
		if ids[i] == &"":
			continue
		var card := _make_card(ids[i])  # pointer input is routed by the table (_on_root_input)
		card.position = hand_position(i)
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
	var hp := player.health.current_health
	_shuffle_button.disabled = busy or hp <= RunCardState.SHUFFLE_HP_COST
	_shuffle_button.tooltip_text = "Bloqueado: resta 1 de vida" if hp <= RunCardState.SHUFFLE_HP_COST else ""
	if mode == Mode.DRAW:
		var tail := "  ·  cartas %d/%d" % [rc.owned.size(), rc.capacity]
		var hint := "Escolha uma carta e depois a posição da mão que ela substitui"
		if rc.option_ids().is_empty():
			hint = "Sem cartas na reserva para tirar"
		_message.text = hint + tail
	_title.text = "Tiragem de tarô" if mode == Mode.DRAW else "Inventário cheio"


func _on_option_clicked(i: int) -> void:
	if busy or mode != Mode.DRAW:
		return
	if selected_option >= 0 and selected_option < _option_nodes.size():
		_set_glow(_option_nodes[selected_option], false)
	selected_option = i if selected_option != i else -1
	if selected_option >= 0:
		_set_glow(_option_nodes[i], true)
		_message.text = "Agora clique na posição da mão (1, 2 ou 3) que ela vai substituir"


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
			_burst(target + CARD_SIZE / 2.0, GOLD, 10)
			_play("reveal")
			_refresh_hand()
			_refresh_options(true)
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
		_highlight_slot(slot_at(point))
	elif _press_option >= 0 and point.distance_to(_press_pos) > 6.0:
		drag_option = _press_option
		var card := _option_nodes[drag_option]
		card.z_index = 60
		_play("deal")
		var tween := _ui_tween()  # anticipation: a short squash, then the card lifts
		tween.tween_property(card, "scale", Vector2.ONE * 0.94, 0.05)
		tween.tween_property(card, "scale", Vector2.ONE * 1.18, 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func on_pointer_released(point: Vector2) -> void:
	if drag_option >= 0:
		var option := drag_option
		drag_option = -1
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


func _highlight_slot(hot: int) -> void:
	for i in _slot_frames.size():
		var on := i == hot
		(_slot_frames[i] as Panel).add_theme_stylebox_override(
			"panel",
			_box(
				Color(0.2, 0.17, 0.05, 0.85) if on else Color(0.03, 0.03, 0.1, 0.8),
				GOLD if on else BORDER.darkened(0.2),
				3 if on else 2
			)
		)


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
	player.health.decrease_health(result["cost"])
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
	# 1. SHUFFLE: anticipation (the deck gathers), quick riffles side to side, small overshoot
	tween.tween_property(_deck, "scale", Vector2(0.92, 0.92), t_shuffle * 0.2).set_ease(Tween.EASE_OUT)
	for step in 3:
		var dx := 14.0 if step % 2 == 0 else -14.0
		tween.tween_property(_deck, "position:x", deck_position().x + dx, t_shuffle * 0.2).set_trans(Tween.TRANS_SINE)
		tween.parallel().tween_property(_deck, "rotation_degrees", dx * 0.5, t_shuffle * 0.2)
	tween.tween_property(_deck, "position:x", deck_position().x, t_shuffle * 0.1)
	tween.parallel().tween_property(_deck, "rotation_degrees", 0.0, t_shuffle * 0.1)
	tween.parallel().tween_property(_deck, "scale", Vector2.ONE * 1.06, t_shuffle * 0.1)
	tween.tween_callback(_play.bind("deal"))
	tween.tween_callback(_burst.bind(deck_position() + CARD_SIZE / 2.0, BORDER, 8))
	# 2. DEAL: each card flies out with overshoot, staggered inside the 350 ms
	var fly := t_deal * 0.6
	var stagger := (t_deal - fly) / maxf(float(ids.size() - 1), 1.0)
	var deal := tween.chain().set_parallel(true)
	deal.tween_property(_deck, "scale", Vector2.ONE, t_deal * 0.3)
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
	for f in _slot_frames:
		f.visible = false
	_shuffle_button.visible = false
	_close_button.visible = false
	_refuse_button.visible = true
	var can_collect := PickupResolver.can_send_to_collection(player.pending_card, Globals.current_profile())
	_collect_button.visible = can_collect
	_refuse_button.position.x = _center().x + (25.0 if can_collect else -70.0)
	_title.text = "Inventário cheio"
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
		card.position = _center() + Vector2(-270 + cell.x * 92, -92 + cell.y * 126)
		card.scale = Vector2.ONE * 0.94
		if rc.equipped.has(unit):
			_set_glow(card, true)
			card.scale = Vector2.ONE * 0.94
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


func _play(key: String) -> void:
	var sound := _sounds.get(key) as AudioStreamPlayer
	if sound:
		sound.play()
