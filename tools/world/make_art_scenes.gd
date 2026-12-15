## Creates the empty art scenes levels/world/art/art_<region>.tscn (RC2) through Godot's own saver (uids stay coherent).
## NEVER overwrites an existing scene: your hand-made work is safe. Run (editor closed or not):
##   godot --headless --path <project> --script res://tools/world/make_art_scenes.gd
extends SceneTree

const TILESET := preload("res://assets/mainTileAsset.tres")


func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://levels/world/art")
	for id: String in WorldMap.REGIONS:
		var path := RegionArt.scene_path(id)
		if ResourceLoader.exists(path):
			print("keep   ", path)
			continue
		var root := RegionArt.new()
		root.name = "RegionArt"
		root.y_sort_enabled = true
		var preview := RegionArtPreview.new()
		preview.name = "Preview"
		preview.region_id = id
		root.add_child(preview)
		preview.owner = root
		var terrain := TileMapLayer.new()
		terrain.name = "Terrain"
		terrain.tile_set = TILESET
		terrain.z_index = -1
		root.add_child(terrain)
		terrain.owner = root
		for node_name in ["Vegetation", "Props"]:
			var holder := Node2D.new()
			holder.name = node_name
			holder.y_sort_enabled = true
			root.add_child(holder)
			holder.owner = root
		for node_name in ["Lighting", "SpawnPoints", "Barriers", "PointsOfInterest"]:
			var holder := Node2D.new()
			holder.name = node_name
			root.add_child(holder)
			holder.owner = root
		var packed := PackedScene.new()
		packed.pack(root)
		print("create ", path, " -> ", ResourceSaver.save(packed, path))
		root.free()
	quit()
