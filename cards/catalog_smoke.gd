extends SceneTree
## Smoke test of the PACKAGED game (Sprint 06): proves that the production cards load through the CardCatalog from
## inside the exported pack. Run by `check_export.ps1 -Boot` (tools folder):
##   godot --headless --main-pack <check.pck> -s res://cards/catalog_smoke.gd
## Prints `CATALOG_SMOKE_OK <n>` or one `CATALOG_SMOKE_FAIL <reason>` per problem; exit code 0 / 1. Nothing in the game
## references this script.

const ORIGINALS: Array[StringName] = [&"basic", &"fire", &"water", &"wind", &"earth", &"life"]


func _initialize() -> void:
	var problems := _check()
	for problem in problems:
		print("CATALOG_SMOKE_FAIL ", problem)
	if problems.is_empty():
		print("CATALOG_SMOKE_OK ", ORIGINALS.size())
	quit(0 if problems.is_empty() else 1)


func _check() -> PackedStringArray:
	var problems := PackedStringArray()
	var listed := ResourceLoader.list_directory(CardCatalog.DIR)
	for id in ORIGINALS:
		if not (listed.has("%s.tres" % id) or listed.has("%s.tres.remap" % id) or listed.has("%s.res" % id)):
			problems.append("cards/defs/%s is not in the package (listing: %s)" % [id, listed])
	# what a RELEASE build would hold: the six originals, nothing experimental, no validation problem
	var release := CardCatalog.scan(true)
	var cards: Dictionary = release["cards"]
	for message: String in release["errors"]:
		problems.append("catalog: " + message)
	for id in ORIGINALS:
		var card: CardDefinition = cards.get(id)
		if card == null:
			problems.append("%s did not load through the catalog" % id)
			continue
		_check_card(card, problems)
	for id: StringName in cards:
		if (cards[id] as CardDefinition).experimental:
			problems.append("%s is experimental and would ship in a release" % id)
	return problems


func _check_card(card: CardDefinition, problems: PackedStringArray) -> void:
	var id := card.id
	if card.mana_cost != roundf(card.mana_cost) or card.mana_cost < 1.0 or card.mana_cost > 10.0:
		problems.append("%s: mana_cost %s is not a whole 1..10" % [id, card.mana_cost])
	if not card.in_collection:
		problems.append("%s: not in the permanent collection" % id)
	var def := card.to_ability_def()
	if def.card_art == null or def.card_icon == null:
		problems.append("%s: card art did not load from the package" % id)
	if card.kind == AbilityDef.Kind.SHOT:
		if card.delivery == null:
			problems.append("%s: no delivery module" % id)
		elif OrbitalArt.layers(OrbitalArt.key_for(def), def.rarity).size() != 3:
			problems.append("%s: orbital art layers missing from the package" % id)
		else:
			var module := def.get_module()
			var dir := def.sheet_dir if def.sheet_dir != "" else module.default_sheet_dir()
			for sheet in module.required_sheets():
				if not ResourceLoader.exists("%s/%s.png" % [dir.trim_suffix("/"), sheet]):
					problems.append("%s: sprite sheet %s/%s.png is not in the package" % [id, dir, sheet])
	elif card.effect == null:
		problems.append("%s: INSTANT card without effect" % id)
	if AbilityTuning.get_def(id) == null:
		problems.append("%s: AbilityTuning.get_def returned null" % id)
