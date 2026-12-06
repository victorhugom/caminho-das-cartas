## M4.1 validation of the world pickups' `item_id` (a place's stable identity): every pickup in every scene must have
## a non-empty, well-formed id that is unique (within its scene and across the game). Reads the .tscn text only.
##
## KNOWN_VIOLATIONS lists defects that exist in the scenes TODAY and need a one-line fix each through the Godot MCP
## (scenes are never edited as text, CLAUDE.md rule 3). The test fails on any violation not listed AND on any listed
## one that no longer exists, so fixing a scene forces removing its line here: the list can only shrink.
extends GdUnitTestSuite

const PICKUP_SCENES: Array[String] = [
	"res://inventory/pickable_items/pickableCard.tscn",
	"res://inventory/pickable_items/pickableGoldKey.tscn",
]
const ID_FORMAT := "^[A-Za-z0-9_]+$"
## "<scene>|<node>|<problem>" -> why it is still there
const KNOWN_VIOLATIONS := {
	"res://levels/dungeons/dungeon_2.tscn|PickableCard|duplicate_in_scene": "same item_id as PickableCard2",
	"res://levels/dungeons/dungeon_2.tscn|PickableCard2|duplicate_in_scene": "same item_id as PickableCard",
	"res://levels/main.tscn|PickableCard5|duplicate_in_scene": "same item_id as PickableCard9",
	"res://levels/main.tscn|PickableCard9|duplicate_in_scene": "same item_id as PickableCard5",
	"res://levels/main.tscn|PickableGoldKey|missing_id": "the hub key has no item_id",
	"res://levels/_test/playgroundMapVictor.tscn|PickableGoldKey|missing_id": "test playground key without item_id",
}


func _scene_files(dir: String, out: Array[String]) -> void:
	if dir.begins_with("res://addons") or dir.begins_with("res://.godot"):
		return
	for sub in DirAccess.get_directories_at(dir):
		_scene_files(dir.path_join(sub), out)
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".tscn"):
			out.append(dir.path_join(f))


## [{scene, node, id}] for every pickup instance of the file (id "" when the property is absent)
func _pickups_in(scene_path: String) -> Array[Dictionary]:
	var text := FileAccess.get_file_as_string(scene_path)
	var pickup_ext_ids: Array[String] = []
	var ext_re := RegEx.create_from_string(r'\[ext_resource [^\]]*path="([^"]+)"[^\]]*id="([^"]+)"')
	for m in ext_re.search_all(text):
		if PICKUP_SCENES.has(m.get_string(1)):
			pickup_ext_ids.append(m.get_string(2))
	var found: Array[Dictionary] = []
	if pickup_ext_ids.is_empty():
		return found
	var node_re := RegEx.create_from_string(r'\[node name="([^"]+)"[^\]]*instance=ExtResource\("([^"]+)"\)\]')
	var id_re := RegEx.create_from_string(r'(?m)^item_id = "([^"]*)"')
	var nodes := node_re.search_all(text)
	for i in nodes.size():
		var m := nodes[i]
		if not pickup_ext_ids.has(m.get_string(2)):
			continue
		var end := nodes[i + 1].get_start() if i + 1 < nodes.size() else text.length()
		var next_header := text.find("\n[", m.get_end())
		if next_header != -1 and next_header < end:
			end = next_header
		var block := text.substr(m.get_end(), end - m.get_end())
		var id_match := id_re.search(block)
		found.append({"scene": scene_path, "node": m.get_string(1), "id": id_match.get_string(1) if id_match else ""})
	return found


func _violations() -> Array[String]:
	var files: Array[String] = []
	_scene_files("res://", files)
	var all: Array[Dictionary] = []
	for f in files:
		all.append_array(_pickups_in(f))
	var violations: Array[String] = []
	var global_count := {}
	var scene_count := {}
	for p in all:
		var key := "%s|%s" % [p["scene"], p["id"]]
		scene_count[key] = int(scene_count.get(key, 0)) + 1
		global_count[p["id"]] = int(global_count.get(p["id"], 0)) + 1
	var id_re := RegEx.create_from_string(ID_FORMAT)
	for p in all:
		var id: String = p["id"]
		var tag := "%s|%s" % [p["scene"], p["node"]]
		if id == "":
			violations.append(tag + "|missing_id")
		elif id_re.search(id) == null:
			violations.append(tag + "|invalid_id")
		elif int(scene_count["%s|%s" % [p["scene"], id]]) > 1:
			violations.append(tag + "|duplicate_in_scene")
		elif int(global_count[id]) > 1:
			violations.append(tag + "|duplicate_across_scenes")
	return violations


func test_the_scanner_finds_the_known_pickups() -> void:
	var files: Array[String] = []
	_scene_files("res://", files)
	var total := 0
	for f in files:
		total += _pickups_in(f).size()
	assert_int(total).is_greater(10)
	assert_int(_pickups_in("res://levels/dungeons/dungeon_2.tscn").size()).is_equal(3)


func test_every_pickup_has_a_unique_valid_id_except_the_known_scene_defects() -> void:
	var found := _violations()
	var unexpected: Array[String] = []
	for v in found:
		if not KNOWN_VIOLATIONS.has(v):
			unexpected.append(v)
	assert_array(unexpected).is_empty()
	var healed: Array[String] = []
	for k: String in KNOWN_VIOLATIONS.keys():
		if not found.has(k):
			healed.append(k)
	assert_array(healed).is_empty()  # fixed in the scene: remove it from KNOWN_VIOLATIONS
