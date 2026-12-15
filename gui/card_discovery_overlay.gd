class_name CardDiscoveryOverlay
extends CanvasLayer
## Card discovery feedback (Polish V0.3). Two outcomes of collecting a card, decided by the PERMANENT profile:
##   first time ever  -> a short reveal: the tarot back, a tremble, the flip to the REAL face, a burst of light,
##                       "Nova carta desbloqueada" and the name, then back to the game. Queued when several arrive.
##   already known    -> a discreet toast that never interrupts the combat.
## It only presents: it never touches mana, charges, the deck or the profile (CardReward decides, this shows).
## Whatever it pauses it restores, and it never unpauses a tree that someone else paused.

signal reveal_started(card: StringName)
signal reveal_finished(card: StringName)
signal toast_shown(card: StringName)

const GROUP := &"card_discovery"
const HEADLINE := "Nova carta desbloqueada"

var config := CardDiscoveryConfig.load_current()
var revealing := false
var reveals_started: Array[StringName] = []  # every card revealed in this session (a card is never revealed twice)

var _queue: Array[StringName] = []
var _paused_by_us := false
var _root: Control
var _toasts: VBoxContainer
var _shown: Array[StringName] = []


## CardReward calls this once per collected card: `first` is true only when the permanent profile just unlocked it.
static func announce(card: StringName, first: bool) -> void:
	var loop := Engine.get_main_loop() as SceneTree
	if loop == null:
		return
	for node in loop.get_nodes_in_group(GROUP):
		(node as CardDiscoveryOverlay).notify_collected(card, first)


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS  # the reveal and the toasts keep animating while the world is paused
	add_to_group(GROUP)
	_root = Control.new()
	_root.name = "Root"
	_root.theme = UiTokens.theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_toasts = VBoxContainer.new()
	_toasts.name = "Toasts"
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toasts.offset_top = 70.0
	_toasts.offset_left = -170.0
	_toasts.offset_right = 170.0
	_toasts.add_theme_constant_override("separation", 4)
	_root.add_child(_toasts)


func _exit_tree() -> void:
	_release_pause()


func notify_collected(card: StringName, first: bool) -> void:
	if AbilityTuning.get_def(card) == null:
		return  # not a card of the game (nothing to show)
	if first and not reveals_started.has(card) and not _queue.has(card):
		_queue.append(card)
		if not revealing:
			_next()
	elif not first:
		_toast(card)


# ---- known card ---------------------------------------------------------------------------------


func _toast(card: StringName) -> void:
	var def := AbilityTuning.get_def(card)
	if def == null:
		return
	while _toasts.get_child_count() >= config.max_toasts:
		_toasts.get_child(0).free()
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel", UiOrnament.panel_style(UiOrnament.Frame.PLAIN, 10.0))
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if def.card_icon != null:
		var icon := TextureRect.new()
		icon.texture = def.card_icon
		icon.custom_minimum_size = Vector2(20, 20)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
	var label := UiTokens.label("%s" % def.label(), 14, UiTokens.PAPER)
	row.add_child(label)
	panel.add_child(row)
	panel.modulate.a = 0.0
	_toasts.add_child(panel)
	var fade := UiTokens.dur(0.18)
	var tween := panel.create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(panel, "modulate:a", 1.0, fade)
	tween.tween_interval(config.toast_seconds)
	tween.tween_property(panel, "modulate:a", 0.0, UiTokens.dur(0.3))
	tween.tween_callback(panel.queue_free)
	_shown.append(card)
	toast_shown.emit(card)


# ---- first discovery ----------------------------------------------------------------------------


func _next() -> void:
	if _queue.is_empty():
		revealing = false
		_release_pause()
		return
	revealing = true
	var card: StringName = _queue.pop_front()
	reveals_started.append(card)
	_hold_pause()
	reveal_started.emit(card)
	_play(card)


func _hold_pause() -> void:
	if config.pause_combat and not get_tree().paused:
		get_tree().paused = true
		_paused_by_us = true


func _release_pause() -> void:
	if _paused_by_us and is_inside_tree():
		get_tree().paused = false
	_paused_by_us = false


func _play(card: StringName) -> void:
	var def := AbilityTuning.get_def(card)
	var beats := config.beats()
	var view := get_viewport().get_visible_rect().size
	var motion := UiTokens.motion_on()
	var stage := Control.new()
	stage.name = "Reveal"
	stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage.mouse_filter = Control.MOUSE_FILTER_STOP  # the reveal swallows every tap: no shot leaks through the UI
	_root.add_child(stage)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.015, 0.06, 0.0)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(dim)
	# the card never takes more than ~half of the screen height, so the texts below it stay clear of the hand
	var scale_px := minf(config.card_scale, view.y * 0.5 / UiTokens.CARD.y)
	var card_size := UiTokens.CARD * scale_px
	var holder := Control.new()
	holder.size = card_size
	holder.position = (view - card_size) * 0.5 + Vector2(0, -view.y * 0.1)
	holder.pivot_offset = card_size * 0.5
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.modulate.a = 0.0
	stage.add_child(holder)
	var back := TextureRect.new()
	back.texture = UiTokens.face_back()
	back.size = card_size
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode = TextureRect.STRETCH_SCALE
	back.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(back)
	var face := CardWidget.new()
	face.bind(def)
	face.scale = Vector2(scale_px, scale_px)
	face.pivot_offset = Vector2.ZERO
	face.visible = false
	face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	holder.add_child(face)
	var flash := ColorRect.new()
	flash.color = Color(1, 0.95, 0.8, 0.0)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(flash)
	var headline := UiTokens.label(HEADLINE, 22, UiTokens.GOLD)
	var name_label := UiTokens.label(def.label(), 30, UiTokens.PAPER)
	for label: Label in [headline, name_label]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size = Vector2(view.x, 36)
		label.modulate.a = 0.0
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(label)
	# the texts sit on an ornamental plate ABOVE the card: below it they ran into the hand of the HUD
	var plate := OrnatePanel.new()
	plate.kind = UiOrnament.Frame.NEBULA
	plate.size = Vector2(minf(440.0, view.x - 24.0), 92.0)
	plate.position = Vector2((view.x - plate.size.x) * 0.5, maxf(holder.position.y - plate.size.y - 10.0, 8.0))
	plate.modulate.a = 0.0
	stage.add_child(plate)
	stage.move_child(plate, headline.get_index())
	headline.position = Vector2(0, plate.position.y + 12.0)
	name_label.position = Vector2(0, plate.position.y + 44.0)
	var tween := stage.create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	# 1) intro: dim + the back fades in
	tween.tween_property(dim, "color:a", 0.72, beats[0])
	tween.parallel().tween_property(holder, "modulate:a", 1.0, beats[0])
	# 2) anticipation: a tremble that grows (skipped on reduced motion, the card just waits)
	if motion:
		var steps := 8
		for i in steps:
			var amp := 3.0 * float(i + 1) / float(steps)
			var dx := amp if i % 2 == 0 else -amp
			tween.tween_property(holder, "position:x", holder.position.x + dx, beats[1] / steps)
		tween.tween_property(holder, "position:x", holder.position.x, 0.0)
	else:
		tween.tween_interval(beats[1])
	# 3) flip to the real face
	var half := beats[2] * 0.5
	tween.tween_property(holder, "scale:x", 0.02, half)
	tween.tween_callback(
		func() -> void:
			back.visible = false
			face.visible = true
	)
	tween.tween_property(holder, "scale:x", 1.0, half)
	# 4) impact: flash, punch, burst, the texts arrive
	tween.tween_callback(
		func() -> void:
			_burst(stage, holder.position + card_size * 0.5, motion)
			GlobalAudio.cue(&"card.discover")  # plays_when_paused: the reveal runs inside a paused tree
	)
	if motion:
		tween.tween_property(flash, "color:a", 0.55, 0.0)
		tween.tween_property(flash, "color:a", 0.0, beats[3])
		tween.parallel().tween_property(holder, "scale", Vector2(1.08, 1.08), beats[3] * 0.4)
		tween.tween_property(holder, "scale", Vector2.ONE, beats[3] * 0.6)
	tween.parallel().tween_property(headline, "modulate:a", 1.0, beats[3])
	tween.parallel().tween_property(plate, "modulate:a", 1.0, beats[3])
	tween.parallel().tween_property(name_label, "modulate:a", 1.0, beats[3] + 0.05)
	# 5) hold, 6) outro
	tween.tween_interval(beats[4])
	tween.tween_property(stage, "modulate:a", 0.0, beats[5])
	tween.tween_callback(func() -> void: _finish(stage, card))


func _burst(stage: Control, at: Vector2, motion: bool) -> void:
	if not motion or config.burst_particles <= 0:
		return
	var p := CPUParticles2D.new()
	p.position = at
	p.amount = config.burst_particles
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 0.9
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 30.0
	p.direction = Vector2.UP
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 140.0
	p.initial_velocity_max = 320.0
	p.scale_amount_min = 3.0
	p.scale_amount_max = 6.0
	p.color = UiTokens.GOLD
	p.emitting = true
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	stage.add_child(p)


func _finish(stage: Control, card: StringName) -> void:
	if is_instance_valid(stage):
		stage.queue_free()
	reveal_finished.emit(card)
	_next()
