extends SceneTree
## Stabilisation V0.4: milliseconds spent in CorruptionDecor.build for region 01 (cold = textures not yet loaded).
var _cur: Node
var _wait := 60


func _initialize() -> void:
	_cur = (load("res://levels/world/region_01_despertar.tscn") as PackedScene).instantiate()
	root.add_child(_cur)


func _process(_d: float) -> bool:
	_wait -= 1
	if _wait > 0:
		return false
	var decor := _cur.find_child("CorruptionDecor", true, false) as CorruptionDecor
	var profile := load("res://environment/profiles/01_ilha.tres") as EnvironmentProfile
	var t0 := Time.get_ticks_usec()
	decor.build(_cur, profile, 7)
	print("DECOR_COST warm_build_ms=", (Time.get_ticks_usec() - t0) / 1000.0, " count=", decor.count)
	decor.clear()
	var cold := load("res://environment/profiles/01_despertar.tres") as EnvironmentProfile
	t0 = Time.get_ticks_usec()
	decor.build(_cur, cold, 9)
	print("DECOR_COST second_build_ms=", (Time.get_ticks_usec() - t0) / 1000.0, " count=", decor.count)
	quit()
	return false
