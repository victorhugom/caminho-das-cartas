## M4.4: Lilia keeps a function in the card system: she orients the player about the collection, the journey deck, new
## cards and power cards, and keeps her authored greeting. Pure content, no scene needed.
extends GdUnitTestSuite

const AUTHORED := "res://conversation/conversations/lilia_choose_cards_conversation.tres"


func _profile_with(cards: Array[StringName]) -> PlayerProfile:
	var profile := PlayerProfile.create_new(5)
	for id in cards:
		profile.unlock_card(id, "")
	return profile


func test_a_new_player_is_told_there_is_only_the_basic_card() -> void:
	var lines := LiliaGuide.lines(PlayerProfile.create_new(5))
	assert_str(lines[0]).contains("só tem a carta Básica")
	assert_int(lines.size()).is_equal(2)


func test_a_player_with_new_cards_is_told_about_them() -> void:
	var lines := LiliaGuide.lines(_profile_with([&"fire", &"water"]))
	assert_str(lines[0]).contains("3 carta(s)")
	assert_bool(lines.any(func(l: String) -> bool: return l.contains("2 carta(s) nova(s)"))).is_true()


func test_a_found_power_card_is_explained() -> void:
	var profile := PlayerProfile.create_new(5)
	profile.find_single_use(&"unlock_monster", "S")
	assert_bool(LiliaGuide.lines(profile).any(func(l: String) -> bool: return l.contains("carta de poder"))).is_true()


func test_the_conversation_keeps_the_authored_greeting_and_offers_the_deck_preparation() -> void:
	var authored := load(AUTHORED) as Conversation
	var conv := LiliaGuide.conversation(authored, PlayerProfile.create_new(5))
	assert_str(conv.messages[0].message_id).is_equal("OLA")
	assert_str(conv.messages[1].message_id).is_equal("OLA2")
	var last := conv.messages[conv.messages.size() - 1]
	assert_str(last.message_id).is_equal("PREPARAR")
	assert_bool(last.has_cancel).is_true()  # she can be declined
	for message in conv.messages:
		assert_str(message.char_name).is_equal("Lilia")
