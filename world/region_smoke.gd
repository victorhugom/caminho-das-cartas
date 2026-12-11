extends Node
## Smoke test of the PACKAGED game, level 2 (Stabilisation V0.4 closing): after `world_smoke.gd` proves the plans are
## inside the package, this one ENTERS every region through the real Region scene and checks that the plan was
## actually loaded and the world built (terrain, player, encounter). Run by `check_export.ps1 -Boot` as the main scene:
##   godot --headless --main-pack <check.pck> res://world/region_smoke.tscn
## Prints one `REGION_SMOKE_REGION <id> ...` line per region, then `REGION_SMOKE_OK <n>` or `REGION_SMOKE_FAIL <reason>`.

func _ready() -> void:
	var problems := PackedStringArray()
	var ids: Array = WorldMap.REGIONS.keys()
	for id: String in ids:
		Globals.start_new_run()
		var region := (load(WorldMap.REGIONS[id]["scene"]) as PackedScene).instantiate() as Region
		add_child(region)
		await get_tree().process_frame
		await get_tree().process_frame
		var cells := region.ground.get_used_cells().size() if region.ground != null else 0
		var has_player := region.player != null and is_instance_valid(region.player)
		print("REGION_SMOKE_REGION %s layout=%s ground_cells=%d player=%s spawns=%d" % [
			id, region.layout != null, cells, has_player, region.spawn_positions.size()])
		if region.layout == null or region.layout.rows.is_empty():
			problems.append("%s: plan not loaded" % id)
		if cells == 0:
			problems.append("%s: no terrain was built" % id)
		if not has_player:
			problems.append("%s: no player placed" % id)
		region.queue_free()
		await get_tree().process_frame
	for message in problems:
		print("REGION_SMOKE_FAIL ", message)
	if problems.is_empty():
		print("REGION_SMOKE_OK ", ids.size())
	get_tree().quit(0 if problems.is_empty() else 1)
