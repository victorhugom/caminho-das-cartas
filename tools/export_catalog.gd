extends SceneTree
## Writes the REAL card data of the catalog as JSON for the balance simulator (tools/balance): every CardDefinition of
## res://cards/defs/ described with CardEditor.describe, plus the global mana economy. Run by tools\export-catalog.ps1:
##   godot --headless --path <testbed> -s res://tools/export_catalog.gd -- --out <file.json>
## Prints `CATALOG_OK <n cards>` or `CATALOG_ERROR <message>`. The simulator never parses scripts or constants.


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var at := args.find("--out")
	if at < 0 or at + 1 >= args.size():
		print("CATALOG_ERROR missing --out <file.json>")
		quit(1)
		return
	var scanned := CardCatalog.scan(false)
	var cards: Dictionary = scanned["cards"]
	var problems: Array = scanned["errors"]
	if not problems.is_empty():
		print("CATALOG_ERROR the catalog has problems: ", " | ".join(PackedStringArray(problems)))
		quit(1)
		return
	var list: Array[CardDefinition] = []
	for id: StringName in cards:
		list.append(cards[id])
	list.sort_custom(
		func(a: CardDefinition, b: CardDefinition) -> bool:
			return a.sort_order < b.sort_order if a.sort_order != b.sort_order else String(a.id) < String(b.id)
	)
	var out := {
		"schema": 1,
		"source": "cards/defs/*.tres through CardEditor.describe (tools/export_catalog.gd); never typed by hand",
		"game":
		{
			"base_damage": AbilityTuning.BASE_DAMAGE,
			"equipped_slots": AbilityTuning.EQUIPPED_SLOTS,
			"mana":
			{
				"start_capacity": AbilityTuning.MANA_START_CAPACITY,
				"max_capacity": AbilityTuning.MANA_MAX_CAPACITY,
				"regen_per_second": AbilityTuning.MANA_REGEN_PER_SECOND,
				"cost_min": AbilityTuning.MANA_COST_MIN,
				"cost_max": AbilityTuning.MANA_COST_MAX,
				"orb_amount": AbilityTuning.MANA_ORB_AMOUNT,
				"per_common_kill": AbilityTuning.MANA_PER_COMMON_KILL,
			},
		},
		"cards": list.map(func(card: CardDefinition) -> Dictionary: return CardEditor.describe(card)),
	}
	var file := FileAccess.open(args[at + 1], FileAccess.WRITE)
	file.store_string(JSON.stringify(out, "\t", true) + "\n")
	file.close()
	print("CATALOG_OK ", list.size())
	quit(0)
