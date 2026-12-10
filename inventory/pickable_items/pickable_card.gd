class_name PickableCard extends PickableItem

const CARD = preload("res://cards/card.tscn")

@onready var card: Card = $Interactable/Card

@export var card_config: CardConfig
## M4.4: makes this pickup a single-use upgrade card (UpgradeCatalog id) instead of a common card
@export var single_use_id: StringName

## "Pegar carta": no name, no element before the pickup (the identity is revealed on collection).
func take_message() -> String:
	return "Pegar carta"


## Every card drop is the same tarot back on the ground; the legacy world sprite and its tint are retired.
func _show_back() -> void:
	var legacy := get_node_or_null("Card") as Sprite2D
	if legacy != null:
		legacy.visible = false
	var light := get_node_or_null("PointLight2D") as PointLight2D
	if light != null:
		light.color = Color(0.55, 0.45, 0.9)
	CardDropView.attach(self)


func _ready() -> void:
	inventory_item = InventoryItem.new()
	_show_back()
	if single_use_id != &"":
		_setup_upgrade()
		return
	if card_config == null:
		# configuration error (M4.1): the pickup stays in the world, says so and warns; PickupResolver.CONFIG_ERROR
		push_warning("PickableCard '%s' has no card_config" % name)
		inventory_item.display_name = "Carta sem configuração"
		inventory_item.item_type = Enums.ITEM_TYPE.Card
		super._ready()
		return

	card.card_config = card_config
	card._ready()

	inventory_item.display_name = card.card_config.Name
	inventory_item.description = "Carta %s" % card.card_config.Name
	var def := AbilityTuning.get_def(PickupResolver.ability_id_of_config(card_config))
	if def != null:  # what is shown is what the card really is (its CardDefinition), not the legacy numbers
		PickupCardView.bind(card, def)
		inventory_item.display_name = def.display_name
		inventory_item.description = "%s: mana %d, recarga %s s" % [def.display_name, roundi(def.mana_cost), def.cooldown]
	inventory_item.item_type = Enums.ITEM_TYPE.Card
	inventory_item.resouce = card_config
	
	super._ready()


## An upgrade pickup: named after the catalog entry; the world sprite carries the PLACEHOLDER tint (never new art).
func _setup_upgrade() -> void:
	inventory_item.display_name = UpgradeCatalog.display_name(single_use_id) if UpgradeCatalog.has(single_use_id) else "?"
	inventory_item.description = "Carta de poder"
	inventory_item.item_type = Enums.ITEM_TYPE.Card
	inventory_item.single_use_id = single_use_id
	inventory_item.item_id = item_id
	if PickupResolver.is_orb_spot(inventory_item, item_id, Globals.current_profile()):
		# the permanent card was already taken: the spot pays a mana orb (placeholder: the card sprite, blue, smaller)
		inventory_item.display_name = "Orbe de mana"
		inventory_item.description = "Recupera %d de mana" % roundi(AbilityTuning.MANA_ORB_AMOUNT)
	super._ready()
