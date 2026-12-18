extends Node
## RC12: orphan probe. Instantiates each real region (fresh run), frees it like the tests do and prints
## Node.print_orphan_nodes() (class + name + path of what stays outside the tree). Same file runs on RC11.2 and RC12.
const REGIONS := ["01_despertar", "03_descoberta", "05_corrupcao"]
var _i := -1
var _wait := 3
var _region: Node
var _extra: Node


func _process(_d: float) -> void:
	_wait -= 1
	if _wait > 0:
		return
	if _region != null:
		_region.free()
		if _extra != null:
			_extra.free()
			_extra = null
		_region = null
		print("ORPHANS_AFTER %s: count=%d" % [REGIONS[_i], int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))])
		Node.print_orphan_nodes()
	_i += 1
	if _i >= REGIONS.size():
		print("ORPHAN_PROBE_DONE")
		get_tree().quit()
		return
	Globals.start_new_run()
	Globals.current_run().world.arrival = ""
	_region = (load(WorldMap.REGIONS[REGIONS[_i]]["scene"]) as PackedScene).instantiate()
	add_child(_region)
	# like the bridge tests: a second region of the same id built while the first is still alive, then both freed
	if _i == 1:
		Globals.start_new_run()
		var second := (load(WorldMap.REGIONS[REGIONS[_i]]["scene"]) as PackedScene).instantiate()
		add_child(second)
		_extra = second
	_wait = 1  # RC12 probe: free in the very next frame (tests free the region before deferred work runs)
