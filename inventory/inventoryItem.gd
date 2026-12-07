class_name InventoryItem extends Resource

#item visual representation
@export var item_id: String
@export var item_type: Enums.ITEM_TYPE
@export var display_name: String
@export var description: String
@export var resouce: Resource
## Single-use permanent card (UpgradeCatalog id); empty for ordinary pickups. Its world spot is a ONE-TIME reward.
@export var single_use_id: StringName
