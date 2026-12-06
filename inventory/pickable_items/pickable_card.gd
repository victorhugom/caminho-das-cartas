class_name PickableCard extends PickableItem

const CARD = preload("res://cards/card.tscn")

@onready var card: Card = $Interactable/Card

@export var card_config: CardConfig

func _ready() -> void:
	inventory_item = InventoryItem.new()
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
	inventory_item.description = "Carta %s" %card.card_config.Name
	inventory_item.item_type = Enums.ITEM_TYPE.Card
	inventory_item.resouce = card_config
	
	super._ready()
