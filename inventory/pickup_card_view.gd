class_name PickupCardView
extends RefCounted
## Sprint 07: a card pickup in the world shows what the card REALLY is. Name, art, icon and uses come from the card's
## CardDefinition (through its AbilityDef), not from the legacy CardConfig numbers (DPS icons, MaxCardUsage) that no
## longer drive combat. The legacy `Card` node stays as the world sprite (animations, outline, dissolve).


static func bind(card: Card, def: AbilityDef) -> void:
	if card == null or def == null:
		return
	card.card_name_label.text = def.label()
	if def.card_art != null:
		card.card_background_sprite.texture = def.card_art
	for old in card.card_icons_container.get_children():
		card.card_icons_container.remove_child(old)
		old.queue_free()
	var icon := TextureRect.new()
	icon.size = Vector2(40, 40)
	icon.custom_minimum_size = icon.size
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = def.card_icon
	icon.use_parent_material = true
	card.card_icons_container.add_child(icon)
	card.usages_remaining_label.visible = def.uses > 0
	card.current_usage = def.uses
