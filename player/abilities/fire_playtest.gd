class_name FirePlaytest
extends RefCounted
## DEBUG-ONLY controlled environment for the Fire meteor (V22 Sprint 02): `tools\playtest.ps1 -Fire` (or `--fire-test` /
## OMDC_FIRE_TEST=1 in a debug build) builds stations around the player to judge the card quickly: one target, a tight
## group (one meteor hurts them all), a dispersed group, targets at and beyond the range limits (rings at 48 and 192 px
## from the card), moving targets, a wall with a target behind it, a closed room (its interior cannot be hit) and live
## Eyes. It reuses the Earth arena (dummy Eyes that never chase or shoot and come back 2 s after dying).
## Exists only in debug builds, spawns nothing in production scenes on disk and touches no .tscn.

## station name -> dummy positions relative to the player
const DUMMIES := {
	"1 alvo": [Vector2(-100, 0)],
	"grupo junto": [Vector2(160, -120), Vector2(182, -112), Vector2(140, -110), Vector2(166, -144)],
	"grupo disperso": [Vector2(60, -190), Vector2(150, -230), Vector2(250, -170), Vector2(300, -80), Vector2(250, 20)],
	"limites de alcance": [Vector2(35, 40), Vector2(190, 40), Vector2(230, 90)],
}
## movers: the dummy walks back and forth along x (amplitude px, seconds for one way)
const MOVERS := [[Vector2(120, 110), 70.0, 1.6], [Vector2(-60, -150), 50.0, 1.2]]
## a wall with one dummy 20 px behind it, inside a meteor radius of a point just in front of it
const WALL := [Vector2(-210, 110), Vector2(4, 120)]
const BEHIND_WALL := Vector2(-230, 110)
## closed room (centre, interior size): the dummy inside cannot be hit from outside
const ROOM_CENTRE := Vector2(-330, -130)
const ROOM_SIZE := Vector2(116, 90)
const ROOM_DUMMY := Vector2(-352, -130)
const LIVE_EYES := [Vector2(-420, -300), Vector2(-380, -340), Vector2(-460, -340)]
## the card orbits ~16 px above the feet: the range rings are drawn around the card
const CARD_CENTRE := Vector2(0, -16)


static func enabled() -> bool:
	if not OS.is_debug_build():
		return false
	return OS.get_environment("OMDC_FIRE_TEST") == "1" or OS.get_cmdline_user_args().has("--fire-test")


## Builds the arena under the player's parent. Returns the arena node.
static func spawn(player: Node2D, def: AbilityDef = null) -> Node2D:
	var arena := FireArena.new()
	arena.set_card(def)
	arena.name = "FirePlaytestArena"
	player.get_parent().add_child.call_deferred(arena)
	arena.global_position = player.global_position
	arena.build.call_deferred()
	return arena


class FireArena:
	extends EarthPlaytest.EarthArena

	var movers_spawned := 0
	var ring_min := 48.0  # the legal range of the card around it (dotted rings); 0 = no ring
	var ring_max := 192.0
	var card_line := ""
	var card_ids: Array[StringName] = []
	var card_index := 0
	var _card_label: Label
	var _mana_label: Label
	var _current_id: StringName = &""

	## Shows the ranges and the numbers of the card under test (null = the Fire meteor defaults, the -Fire arena).
	func set_card(def: AbilityDef) -> void:
		if def == null:
			return
		_current_id = def.id
		var module := def.get_module()
		ring_min = def.target_range_min if module.ground_point() else 0.0
		ring_max = def.target_range if module.ground_point() else 0.0
		if module is SequentialDelivery:
			ring_max = (module as SequentialDelivery).count * (module as SequentialDelivery).spacing
		card_line = (
			"carta %s: dano %s, custo %d, recarga %s s, entrega %s%s, raridade %s"
			% [
				def.id,
				def.damage_mult * AbilityTuning.BASE_DAMAGE,
				roundi(def.mana_cost),
				def.cooldown,
				module.kind_name(),
				" (EXPERIMENTAL)" if def.experimental else "",
				OrbitalArt.rarity_name(def.rarity),
			]
		)
		card_line += "   [F6/F7 carta, F8 raridade]"
		if _card_label != null:
			_card_label.text = card_line
		queue_redraw()

	## DEBUG: F6/F7 = previous/next card, F8 = next rarity of the orbiting card. One session shows every ability.
	func _unhandled_input(event: InputEvent) -> void:
		if not OS.is_debug_build() or not (event is InputEventKey) or not event.pressed or event.echo:
			return
		match (event as InputEventKey).keycode:
			KEY_F6:
				_switch_card(-1)
			KEY_F7:
				_switch_card(1)
			KEY_F9:
				_mana_debug(&"capacity", -1.0 if event.shift_pressed else 1.0)
			KEY_F10:
				_mana_debug(&"regen", 0.0)
			KEY_F11:
				_mana_debug(&"restore", 0.0)
			KEY_F12:
				_mana_debug(&"boost", 0.0)
			KEY_F8:
				var def := AbilityTuning.get_def(card_ids[card_index]) if not card_ids.is_empty() else null
				if def != null:
					def.rarity = (def.rarity + 1) % OrbitalArt.RARITIES.size()
					_show(def)

	## DEBUG mana controls (no restart): F9 / Shift+F9 capacity +1 / -1, F10 base regeneration x0.5 .. x4, F11 refill,
	## F12 temporary x3 regeneration for 8 s.
	func _mana_debug(action: StringName, amount: float) -> void:
		var player := Globals.player
		if player == null or player.mana == null:
			return
		var pool: ManaPool = player.mana
		match action:
			&"capacity":
				pool.set_capacity(pool.maximum + amount)
			&"regen":
				var steps := [0.25, 0.5, 1.0, 2.0]  # units per second; the first is the slow end of the cycle
				var at := steps.find(pool.regen_per_second)
				pool.set_base_regen(steps[(at + 1) % steps.size()])
			&"restore":
				pool.restore(pool.maximum)
			&"boost":
				pool.add_modifier(&"debug_boost", 3.0, 8.0)

	func _process(_delta: float) -> void:
		var player := Globals.player
		if _mana_label == null or player == null or player.mana == null:
			return
		var pool: ManaPool = player.mana
		_mana_label.text = (
			"mana %.1f / %d (max %d)  regen %.2f/s  F9 capacidade  F10 regen  F11 encher  F12 x3 por 8 s"
			% [pool.current, int(pool.maximum), int(pool.hard_cap), pool.regen_rate()]
		)

	func _switch_card(step: int) -> void:
		if card_ids.is_empty():
			card_ids.append_array(CardCatalog.ordered_ids())  # every card: combat AND support (INSTANT) ones
		card_index = posmod(card_index + step, card_ids.size())
		var id := card_ids[card_index]
		var player := Globals.player
		if player == null or AbilityTuning.get_def(id) == null:
			return
		var other := &"earth" if id == &"fire" else &"fire"
		var def := AbilityTuning.get_def(id)
		if id == AbilityTuning.BASIC:
			player.debug_equip([&"basic", &"fire", &"earth"])
		else:
			player.debug_equip([&"basic", id, other])
		if def.is_shot():
			player.select_shot(id)  # a support card is used with its own key (slot 1)
		_show(def)

	func _show(def: AbilityDef) -> void:
		set_card(def)
		var player := Globals.player
		if player != null and player.card_aim != null:
			player.card_aim.set_card(def, false)

	func build() -> void:
		if card_line != "":
			_card_label = _label(card_line, Vector2(-120, 150))
		_mana_label = _label("", Vector2(-120, 160))
		if card_ids.is_empty():
			card_ids.append_array(CardCatalog.ordered_ids())
			card_index = maxi(card_ids.find(_current_id), 0)
		for station in FirePlaytest.DUMMIES:
			for offset: Vector2 in FirePlaytest.DUMMIES[station]:
				_dummy(offset)
			_label(station, FirePlaytest.DUMMIES[station][0] + Vector2(-40, 20))
		for mover: Array in FirePlaytest.MOVERS:
			_mover(mover[0], mover[1], mover[2])
		_label("alvos moveis", FirePlaytest.MOVERS[0][0] + Vector2(-30, 24))
		_wall(FirePlaytest.WALL[0], FirePlaytest.WALL[1])
		_dummy(FirePlaytest.BEHIND_WALL)
		_label("parede protege o alvo de tras", Vector2(-300, 40))
		_room()
		_label("sala fechada: ponto dentro e recusado", FirePlaytest.ROOM_CENTRE + Vector2(-60, 56))
		for offset: Vector2 in FirePlaytest.LIVE_EYES:
			_live_eye(offset)
		_label("Eyes vivos (cacar em movimento)", Vector2(-480, -270))
		queue_redraw()

	func _draw() -> void:
		# the legal range of the meteor around the card: 48 px (nearest) and 192 px (farthest), dotted
		var ink := Color(1.0, 0.6, 0.25, 0.35)
		if ring_min > 0.0:
			FireMeteor.draw_ring(self, FirePlaytest.CARD_CENTRE, ring_min, ink, 3)
		if ring_max > 0.0:
			FireMeteor.draw_ring(self, FirePlaytest.CARD_CENTRE, ring_max, ink, 3)

	func _room() -> void:
		var half := FirePlaytest.ROOM_SIZE / 2.0
		var c := FirePlaytest.ROOM_CENTRE
		_wall(c + Vector2(-half.x - 2, 0), Vector2(4, FirePlaytest.ROOM_SIZE.y + 8))
		_wall(c + Vector2(half.x + 2, 0), Vector2(4, FirePlaytest.ROOM_SIZE.y + 8))
		_wall(c + Vector2(0, -half.y - 2), Vector2(FirePlaytest.ROOM_SIZE.x + 8, 4))
		_wall(c + Vector2(0, half.y + 2), Vector2(FirePlaytest.ROOM_SIZE.x + 8, 4))
		_dummy(FirePlaytest.ROOM_DUMMY)

	## A dummy that walks back and forth along x and comes back 2 s after dying.
	func _mover(offset: Vector2, amplitude: float, seconds: float) -> void:
		var eye := EarthPlaytest.EYE_SCENE.instantiate() as EnemyEye
		eye.speed = 0
		eye.tracking_distance = 0
		eye.position = offset
		add_child(eye)
		movers_spawned += 1
		var tween := eye.create_tween().set_loops()
		tween.tween_property(eye, "position:x", offset.x + amplitude, seconds).set_trans(Tween.TRANS_SINE)
		tween.tween_property(eye, "position:x", offset.x - amplitude, seconds * 2.0).set_trans(Tween.TRANS_SINE)
		tween.tween_property(eye, "position:x", offset.x, seconds).set_trans(Tween.TRANS_SINE)
		eye.tree_exited.connect(_respawn_mover.bind(offset, amplitude, seconds))

	func _respawn_mover(offset: Vector2, amplitude: float, seconds: float) -> void:
		if not is_inside_tree():
			return
		get_tree().create_timer(EarthPlaytest.RESPAWN_SECONDS).timeout.connect(_mover.bind(offset, amplitude, seconds))
