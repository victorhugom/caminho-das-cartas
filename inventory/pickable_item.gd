class_name PickableItem extends Node

signal pickup_resolved(outcome: PickupResolver.Outcome)

@onready var interactable: Interactable = $Interactable
@export var item_id: String

var inventory_item: InventoryItem
## the message the prompt shows while the item can be taken
var _take_message := ""


func _ready() -> void:
	inventory_item.item_id = item_id
	_take_message = take_message()
	interactable.interact_message = _take_message
	# M4.1: "already taken" is RUN state (a new run brings the item back); one-time rewards (the Salsicha) also
	# (single-use cards) consult the permanent profile: a spot already claimed stays empty. Common cards and keys come
	# back every run (D-106).
	if Globals.current_run().is_spot_collected(run_key()):
		queue_free()
		return
	# RC11: a key already acquired (permanent in the profile) is not offered again in later runs
	if inventory_item.item_type == Enums.ITEM_TYPE.Key_Gold and Globals.current_profile().has_key(spot_id()):
		queue_free()
		return
	# an UPGRADE spot already claimed stays: it pays the alternative reward (mana orb, once per run)
	if (
		PickupResolver.is_one_time_spot(inventory_item)
		and inventory_item.single_use_id == &""
		and Globals.current_profile().is_spot_claimed(spot_id())
	):
		queue_free()


## The prompt shown before taking it. Cards override this: a drop never names what it is until it is collected.
func take_message() -> String:
	return "Pegar %s" % inventory_item.display_name


## Stable id of the place (designer-set `item_id`; validated by tests/test_item_ids.gd).
func spot_id() -> String:
	return item_id


## Key of this pickup inside one run: scene + id + node name, so even a missing or duplicated id can never hide
## another item (the ids are still being fixed in the scenes, see the item-id validation test).
func run_key() -> String:
	var scene := get_tree().current_scene
	var scene_path := scene.scene_file_path if scene != null else ""
	return "%s|%s|%s" % [scene_path, item_id, name]


## called when the player interacts with object
func interact(body: Node) -> void:
	if body.has_method("collect_pickup"):
		body.collect_pickup(self)
		return
	# a body without the pickup flow (should not happen): same as before, add and consume
	var inventory := body.get_node("Inventory") as Inventory
	assert(inventory != null, "Error: Inventory not found, check if inventory is in the actor, is in the root and with the name 'Inventory' case sensitive")
	inventory.add_item(inventory_item)
	Globals.current_run().collect_spot(run_key())
	queue_free()


## The player took it (granted or reserved): it leaves the world for the rest of the run.
func consume() -> void:
	Globals.current_run().collect_spot(run_key())
	queue_free()


## The player could not/would not take it now: it stays and the prompt says why.
func keep_in_world(reason: String) -> void:
	if interactable != null:
		interactable.interact_message = reason if reason != "" else _take_message


func _on_interactable_interact(body: Node2D) -> void:
	self.interact(body)
