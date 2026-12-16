class_name PickableGoldKey extends PickableItem

func _ready() -> void:
	inventory_item = InventoryItem.new()
	inventory_item.display_name = "Chave Dourada"
	inventory_item.description = "Chave Dourada"
	inventory_item.item_type = Enums.ITEM_TYPE.Key_Gold
	
	super._ready()


## RC11: the key's permanent identity. The designer-set `item_id`; a key scene that has none falls back to its run key
## (scene + node name), so even an unnamed key is recorded once and never duplicated.
func spot_id() -> String:
	return item_id if item_id != "" else run_key()
