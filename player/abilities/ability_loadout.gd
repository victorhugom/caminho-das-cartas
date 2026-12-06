class_name AbilityLoadout
extends RefCounted
## The 3 equipped abilities (keys 1/2/3). Empty slot = &"". Plain slots here; the deck (M3.3) decides what goes in.

var slots: Array[StringName] = []


func _init(ids: Array[StringName] = AbilityTuning.DEFAULT_LOADOUT) -> void:
	for i in AbilityTuning.EQUIPPED_SLOTS:
		slots.append(ids[i] if i < ids.size() else &"")


func ability_at(slot: int) -> StringName:
	return slots[slot] if slot >= 0 and slot < slots.size() else &""
