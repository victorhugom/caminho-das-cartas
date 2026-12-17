extends Node
## RC12: manifesto dos spots de capacidade (mana M1-M4 / vida V1-V6) lido das regioes REAIS num perfil virgem.
## Imprime: id persistente | spot | regiao | celula global | posicao do mundo | obrigatorio | selado | condicao de acesso.
## Roda com tools/diag/run_enemy_tier_audit.ps1-like (cena casca gerada); ver run_upgrade_manifest.ps1.
const REGIONS := ["01_despertar", "02_primeiro_contato", "03_descoberta", "04_travessia", "05_corrupcao", "s_santuario", "d_desafio", "x_segredo"]

var _i := -1
var _wait := 3
var _region: Node


func _process(_d: float) -> void:
	_wait -= 1
	if _wait > 0:
		return
	if _region != null:
		_report()
		_region.queue_free()
		_region = null
	_i += 1
	if _i >= REGIONS.size():
		print("MANIFEST_DONE")
		get_tree().quit()
		return
	Globals.start_new_run()
	Globals.current_run().world.arrival = ""
	_region = (load(WorldMap.REGIONS[REGIONS[_i]]["scene"]) as PackedScene).instantiate()
	get_tree().root.add_child(_region)
	_wait = 6


func _report() -> void:
	for p: RegionPedestal in _region.pedestals:
		if p.kind != RegionPedestal.Kind.UPGRADE:
			continue
		var upgrade: String = p.value
		var access := "livre"
		if p.sealed:
			access = "selado: vencer o encontro da regiao"
		elif _region.mandatory_upgrades.has(upgrade):
			access = "obrigatorio: a ponte principal de saida so abre depois de coletar"
		print(
			"MANIFEST | %s | %s | %s | stat=%s | cell=%s | pos=%s | mandatory=%s | sealed=%s | %s"
			% [
				upgrade,
				p.claim_key,
				REGIONS[_i],
				"mana" if UpgradeCatalog.stat_of(upgrade) == UpgradeCatalog.Stat.MANA else "vida",
				p.position,
				p.global_position.round(),
				_region.mandatory_upgrades.has(upgrade),
				p.sealed,
				access
			]
		)
