## Polish V0.3: every card drop is the same tarot back and never names what it is before collection.
extends GdUnitTestSuite

const PICKABLE := "res://inventory/pickable_items/pickableCard.tscn"


func _spawn(card_cfg: String = "res://cards/configs/card_config_fire_shoot.tres") -> PickableCard:
	var p := (load(PICKABLE) as PackedScene).instantiate() as PickableCard
	p.card_config = load(card_cfg)
	p.item_id = "TEST_DROP_%d" % randi()
	add_child(p)
	return p


func test_the_prompt_never_names_the_card() -> void:
	var p := _spawn()
	assert_str(p.interactable.interact_message).is_equal("Pegar carta")
	for element in ["fire", "water", "earth", "air"]:
		assert_str(p.interactable.interact_message.to_lower()).not_contains(element)
	p.queue_free()


func test_all_drops_share_the_same_back_sprite() -> void:
	var a := _spawn("res://cards/configs/card_config_fire_shoot.tres")
	var b := _spawn("res://cards/configs/card_config_water_shoot.tres")
	var va := a.get_node("CardDropView") as CardDropView
	var vb := b.get_node("CardDropView") as CardDropView
	assert_object(va).is_not_null()
	assert_object(va.sprite.texture).is_same(vb.sprite.texture)
	assert_object(va.sprite.texture).is_same(UiTokens.face_back())
	assert_bool(a.get_node("Card").visible).is_false()  # the legacy placeholder sprite is retired
	a.queue_free()
	b.queue_free()


func test_blocked_pickups_do_not_reveal_the_card_either() -> void:
	var item := InventoryItem.new()
	item.display_name = "Carta de Fogo"
	for outcome in [
		PickupResolver.Outcome.DECK_FULL, PickupResolver.Outcome.NOT_IMPLEMENTED, PickupResolver.Outcome.NO_ROOM
	]:
		assert_str(PickupResolver.message(outcome, item)).not_contains("Fogo")
