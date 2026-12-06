class_name Inventory extends Node2D
## What the player carries in THIS run (keys, picked-up cards). The list lives in RunState (it survives scene
## changes and disappears with the run); nothing is written to disk. The permanent progress is PlayerProfile.
## (Until M4.0b this node saved `user://inventory_data.tres`, which made keys and pickups permanent between runs.)

signal item_added(item: InventoryItem)

## the current run's items (same array object for every Inventory node of the run)
var items: Array[InventoryItem]:
	get:
		return Globals.current_run().items


## `announce` = false adds without the item_added signal (the caller already did what the signal triggers).
func add_item(item: InventoryItem, announce := true) -> void:
	items.append(item)
	if announce:
		item_added.emit(item)


func has_item(item_type: Enums.ITEM_TYPE) -> Array[InventoryItem]:
	var items_found: Array[InventoryItem] = []
	for item in items:
		if item.item_type == item_type:
			items_found.append(item)

	return items_found
