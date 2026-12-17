extends Node
## RC12 diagnostic: does every route that creates an enemy apply the texture of its tier?
## Part A: every catalog id spawned through EnemyCatalog.spawn (what the encounters use): requested id, family, tier,
##         configured sheet (definition), applied texture (the Sprite2D after _ready), aura nodes.
## Part B: the REAL regions with their ambient encounters running: every enemy they materialize.
## Part C: the enemies placed by hand in the dungeons / main map (base scene, no definition = tier 1 by design).
## Run: .\tools\diag\run_enemy_tier_audit.ps1 (builds the shell scene so the autoloads exist)
const REGIONS := ["03_descoberta", "04_travessia", "05_corrupcao"]
const SCENES_C := [
	"res://levels/dungeons/dungeon_1.tscn",
	"res://levels/dungeons/dungeon_2.tscn",
	"res://levels/dungeons/dungeon_3.tscn",
	"res://levels/dungeons/dungeon_4.tscn",
	"res://levels/main.tscn",
]

var _stage := -1
var _wait := 0
var _holder: Node2D
var _region: Node
var _index := 0
var _bad := 0


func _ready() -> void:
	_wait = 3  # the first spawn happens in _process, once the tree is up (a _ready spawn would run before it is settled)


func _spawn_catalog() -> void:
	Globals.start_new_run()
	_holder = Node2D.new()
	get_tree().root.add_child(_holder)
	for id in EnemyCatalog.ids():
		var enemy := EnemyCatalog.spawn(id, _holder, Vector2(100, 100)) as Node2D
		if enemy != null:
			enemy.set_meta(&"audit_id", id)
	_stage = 0
	_wait = 6


func _process(_d: float) -> void:
	_wait -= 1
	if _wait > 0:
		return
	match _stage:
		-1:
			_spawn_catalog()
		0:
			print("== A: catalog -> applied texture")
			for enemy in _holder.get_children():
				_report(enemy, String(enemy.get_meta(&"audit_id")))
			_holder.queue_free()
			_stage = 1
			_next_region()
		1:
			print("== B: region %s (ambient encounter, %d enemies)" % [REGIONS[_index], _enemies(_region).size()])
			for enemy in _enemies(_region):
				var definition: Variant = enemy.get("definition")
				_report(enemy, String((definition as EnemyDefinition).id) if definition != null else "(no definition)")
			_region.queue_free()
			_index += 1
			if _index < REGIONS.size():
				_next_region()
			else:
				_stage = 2
				_index = 0
				_next_scene()
		2:
			print("== C: %s" % SCENES_C[_index])
			for enemy in _enemies(_region):
				var definition: Variant = enemy.get("definition")
				_report(enemy, "(hand placed) def=%s" % ("none = tier 1 base scene" if definition == null else str(definition)))
			_region.queue_free()
			_index += 1
			if _index < SCENES_C.size():
				_next_scene()
			else:
				print("AUDIT_DONE mismatches=%d" % _bad)
				get_tree().quit()
	return


func _next_region() -> void:
	Globals.start_new_run()
	Globals.current_run().world.arrival = ""
	_region = (load(WorldMap.REGIONS[REGIONS[_index]]["scene"]) as PackedScene).instantiate()
	get_tree().root.add_child(_region)
	_wait = 400  # ambient encounters spawn the standing population on activation and the rest over time


func _next_scene() -> void:
	Globals.start_new_run()
	_region = (load(SCENES_C[_index]) as PackedScene).instantiate()
	get_tree().root.add_child(_region)
	_wait = 30


func _enemies(node: Node) -> Array[Node]:
	var out: Array[Node] = []
	for candidate in node.find_children("*", "CharacterBody2D", true, false):
		if "definition" in candidate:
			out.append(candidate)
	return out


func _report(enemy: Node, label: String) -> void:
	var definition := enemy.get("definition") as EnemyDefinition
	var sprite := enemy.get_node_or_null("Sprite2D") as Sprite2D
	var applied := sprite.texture.resource_path.trim_prefix("res://assets/enemies/") if sprite != null and sprite.texture != null else "none"
	var configured := "-"
	var ok := true
	if definition != null:
		configured = (
			definition.sprite_sheet.resource_path.trim_prefix("res://assets/enemies/")
			if definition.sprite_sheet != null
			else "(scene base)"
		)
		if definition.sprite_sheet != null:
			ok = sprite != null and sprite.texture == definition.sprite_sheet
	var aura_nodes := 0
	for child in enemy.get_children():
		if child is EnemyAura or String(child.name).begins_with("Aura"):
			aura_nodes += 1
	if not ok:
		_bad += 1
	print(
		"%s | %s | requested=%s family=%s tier=%s | configured=%s | applied=%s | auras=%d | self_modulate=%s | light=%s"
		% [
			"OK " if ok else "BAD",
			enemy.name,
			label,
			definition.family if definition != null else "?",
			definition.tier if definition != null else "?",
			configured,
			applied,
			aura_nodes,
			sprite.self_modulate if sprite != null else "?",
			(enemy.get_node_or_null("PointLight2D") as PointLight2D).color if enemy.get_node_or_null("PointLight2D") != null else "-"
		]
	)
