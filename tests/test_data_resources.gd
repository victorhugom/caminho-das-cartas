## Data-integrity tests for the Resource-driven content (cards and conversations).
## Read-only: loads resources and checks invariants, never saves anything.
extends GdUnitTestSuite

const FileScan := preload("res://tests/support/file_scan.gd")


func test_card_configs_are_valid() -> void:
	var problems := PackedStringArray()
	var paths := FileScan.list_files("res://cards/configs", [".tres"])
	assert_int(paths.size()).is_greater(0)
	for path in paths:
		var config := load(path) as CardConfig
		if config == null:
			problems.append("%s: not a CardConfig" % path)
			continue
		if config.Name.strip_edges() == "":
			problems.append("%s: empty Name" % path)
		if config.MaxCardUsage <= 0:
			problems.append("%s: MaxCardUsage must be > 0 (got %d)" % [path, config.MaxCardUsage])
		if config.CardData == null:
			problems.append("%s: CardData is null" % path)
	assert_array(problems).override_failure_message("Invalid card configs: %s" % [problems]).is_empty()


func test_card_data_matches_card_type() -> void:
	# CardType decides how the card is used; the CardData subtype must agree.
	var problems := PackedStringArray()
	for path in FileScan.list_files("res://cards/configs", [".tres"]):
		var config := load(path) as CardConfig
		if config == null or config.CardData == null:
			continue
		match config.CardType:
			Enums.CARD_TYPE.Projectile:
				if not config.CardData is CardDataProjectile:
					problems.append("%s: Projectile card without CardDataProjectile" % path)
			Enums.CARD_TYPE.Life:
				if not config.CardData is CardDataHealth:
					problems.append("%s: Life card without CardDataHealth" % path)
			Enums.CARD_TYPE.Transform:
				if not config.CardData is CardDataTransformation:
					problems.append("%s: Transform card without CardDataTransformation" % path)
	assert_array(problems).override_failure_message("CardType/CardData mismatch: %s" % [problems]).is_empty()


func test_projectile_cards_have_sane_numbers() -> void:
	var problems := PackedStringArray()
	for path in FileScan.list_files("res://cards/configs", [".tres"]):
		var config := load(path) as CardConfig
		if config == null or not config.CardData is CardDataProjectile:
			continue
		var data := config.CardData as CardDataProjectile
		if data.DPS <= 0:
			problems.append("%s: DPS must be > 0" % path)
		if data.projectile_speed <= 0:
			problems.append("%s: projectile_speed must be > 0" % path)
		if data.shoot_speed <= 0:
			problems.append("%s: shoot_speed must be > 0" % path)
		if data.projectile_config == null:
			problems.append("%s: projectile_config is null" % path)
	assert_array(problems).override_failure_message("Projectile cards with invalid numbers: %s" % [problems]).is_empty()


func test_conversations_are_valid() -> void:
	var problems := PackedStringArray()
	var paths := FileScan.list_files("res://conversation/conversations", [".tres"])
	assert_int(paths.size()).is_greater(0)
	for path in paths:
		var conversation := load(path) as Conversation
		if conversation == null:
			problems.append("%s: not a Conversation" % path)
			continue
		if conversation.messages.is_empty():
			problems.append("%s: no messages" % path)
		for i in conversation.messages.size():
			var msg := conversation.messages[i]
			if msg == null or msg.message.strip_edges() == "":
				problems.append("%s: message %d is empty" % [path, i])
	assert_array(problems).override_failure_message("Invalid conversations: %s" % [problems]).is_empty()
