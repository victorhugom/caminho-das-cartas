extends SceneTree
## Stabilisation V0.4: number of decorations drawn per scene (proves legacy regions did not change).
const SCENES := [
	"res://levels/world/region_01_despertar.tscn",
	"res://levels/world/region_02_primeiro_contato.tscn",
	"res://levels/world/region_03_descoberta.tscn",
	"res://levels/world/region_04_travessia.tscn",
	"res://levels/world/region_05_corrupcao.tscn",
	"res://levels/world/region_06_encontro.tscn",
]
var _i := -1
var _wait := 0
var _cur: Node


func _initialize() -> void:
	_next()


func _next() -> void:
	_i += 1
	if _cur:
		_cur.queue_free()
		_cur = null
	if _i >= SCENES.size():
		quit()
		return
	_cur = (load(SCENES[_i]) as PackedScene).instantiate()
	root.add_child(_cur)
	_wait = 40


func _process(_d: float) -> bool:
	if _cur == null:
		return false
	_wait -= 1
	if _wait > 0:
		return false
	var d := _cur.find_child("CorruptionDecor", true, false) as CorruptionDecor
	var sig := 0
	if d != null:
		for s: Node in d._all():
			sig += int((s as Node2D).global_position.x * 31 + (s as Node2D).global_position.y * 17)
	print("DECOR ", SCENES[_i].get_file(), " count=", d.count if d else -1, " signature=", sig)
	_next()
	return false
