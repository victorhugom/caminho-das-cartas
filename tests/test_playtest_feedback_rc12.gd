## RC12 playtest feedback: the orbit card never stays on a stale card, a melee chain cannot stun-lock the player, the mana
## card is anonymous in the world and uses the mana art, and the mana sits on the left of the bar.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"
const DUNGEON_1 := "res://world/dungeon_1.tscn"

var _holder: Node2D


func after_test() -> void:
	if is_instance_valid(_holder):
		_holder.free()


func _player() -> Player:
	_holder = Node2D.new()
	_holder.scene_file_path = DUNGEON_1
	_holder.add_child(Node2D.new())
	get_tree().root.add_child(_holder)
	get_tree().current_scene = _holder
	var player := (load(PLAYER_SCENE) as PackedScene).instantiate() as Player
	player.position = Vector2(400, 400)
	_holder.add_child(player)
	return player


func test_an_orbit_card_whose_swap_was_killed_midway_is_repaired_to_the_active_card() -> void:
	var aim := CardAim.new()
	add_child(aim)
	var basic := AbilityTuning.get_def(AbilityTuning.BASIC)
	var water := AbilityTuning.get_def(&"water")
	aim.set_card(basic, false)
	aim.set_card(water)  # the swap starts: the new art is drawn by a callback
	aim._swap_tween.kill()  # ... and it never finishes (killed / paused node)
	assert_object(aim.orbit_art()).is_same(basic.card_art)  # the stale state of the playtest
	await await_idle_frame()
	await await_idle_frame()
	assert_object(aim.orbit_art()).is_same(water.card_art)
	aim.set_card(basic)  # back to the normal shot: the orbit follows
	await await_millis(300)
	assert_object(aim.orbit_art()).is_same(basic.card_art)
	assert_float(aim._glyph.scale.x).is_equal(1.0)
	aim.free()


func test_selecting_the_water_card_and_then_the_basic_shot_changes_the_orbit_card_back() -> void:
	var player := _player()
	player.select_shot(&"water", false)
	assert_object(player.card_aim.orbit_art()).is_same(AbilityTuning.get_def(&"water").card_art)
	player.select_shot(AbilityTuning.BASIC)
	await await_millis(300)
	assert_str(player.orbit_card_name).is_equal(String(AbilityTuning.BASIC))
	assert_object(player.card_aim.orbit_art()).is_same(AbilityTuning.get_def(AbilityTuning.BASIC).card_art)


func test_a_hit_protects_the_player_long_enough_to_walk_away_so_melee_cannot_chain_stuns() -> void:
	var player := _player()
	player.health.current_health = player.health.max_health
	player.hurt_box.can_be_hurt = player.can_take_damage()
	var before := player.health.current_health
	player.hurt_box.take_hit(1.0, null)
	assert_int(player.health.current_health).is_equal(before - 1)
	assert_bool(player.is_being_hit).is_true()
	# the stun lasts 0.4 s; the protection outlasts it, so the next swing of the same enemy finds an untouchable player
	assert_float(Player.HIT_GRACE).is_greater(0.4 + 0.3)
	assert_bool(player.can_take_damage()).is_false()
	player.hurt_box.can_be_hurt = player.can_take_damage()
	player.hurt_box.take_hit(1.0, null)
	assert_int(player.health.current_health).is_equal(before - 1)  # the second hit of the chain did nothing
	player.hit_grace_left = 0.0
	assert_bool(player.can_take_damage()).is_true()


func test_a_mana_card_in_the_world_is_an_anonymous_card_and_uses_the_mana_art() -> void:
	for id in UpgradeCatalog.DEMO_MANA:
		var face := AbilityTuning.get_def(id).face_art
		assert_str(face.resource_path).ends_with("/face_v03/art/mana.png")
	var run_world := WorldState.new()
	var pedestal := RegionPedestal.new()
	pedestal.setup(RegionPedestal.Kind.UPGRADE, "upg_arcane_2", "upgrade:test:b", "", "Carta", run_world)
	add_child(pedestal)
	await await_idle_frame()
	assert_object(pedestal.drop_view).is_not_null()
	assert_object(pedestal.drop_view.get_node_or_null("Back/ManaMark")).is_null()
	pedestal.free()


func test_the_mana_is_left_of_the_cards_and_the_ammunition_right_of_them() -> void:
	for view in [Vector2(1152.0, 648.0), Vector2(2000.0, 1250.0), Vector2(1280.0, 720.0)]:
		var mana := HudGeometry.to_view(HudGeometry.MANA_CENTER, view).x
		var ammo := HudGeometry.ammo_centers(3, view)[0].x
		var hand_left: float = HudGeometry.hand_pose_view(0, HudGeometry.Pose.REST, view)["center"].x
		var hand_right: float = HudGeometry.hand_pose_view(2, HudGeometry.Pose.REST, view)["center"].x
		assert_float(mana).is_less(hand_left)
		assert_float(ammo).is_greater(hand_right)
