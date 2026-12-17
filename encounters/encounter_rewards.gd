class_name EncounterRewards
extends RefCounted
## Entrega da recompensa de um encontro/area (Sprint 09C) usando SOMENTE os mecanismos que ja existem:
## carta = RunCardState.acquire + CardReward.unlock (colecao permanente), orbe de mana = AbilityTuning.MANA_ORB_AMOUNT,
## cura = Health.increase_health. Nenhuma regra de economia nova. A chave `claim_key` garante UMA entrega por run.

const SUPPORT_IDS: Array[String] = ["xama_t1"]
## RC12: the text of a reward that could NOT be saved. Nothing was granted and the run claim is released, so the
## player can try again (the profile never says "acquired" for something that is not on disk).
const SAVE_FAILED_TEXT := "Nao foi possivel salvar o progresso"


## Devolve o texto mostrado ao jogador ("" = nada entregue, p.ex. ja entregue antes).
static func grant(
	player: Node, kind: EncounterDefinition.Reward, value: String, claim_key: String, world: WorldState
) -> String:
	if kind == EncounterDefinition.Reward.NONE or world == null or not world.claim(claim_key):
		return ""
	var text := _deliver(player, kind, value, claim_key)
	if text == SAVE_FAILED_TEXT:
		world.claimed.erase(claim_key)  # recoverable: the same spot can be tried again
	else:
		RunTelemetry.count(&"rewards")
	return text


static func _deliver(player: Node, kind: EncounterDefinition.Reward, value: String, claim_key: String) -> String:
	match kind:
		EncounterDefinition.Reward.CARD:
			return _grant_card(player, StringName(value), claim_key)
		EncounterDefinition.Reward.MANA_ORB:
			var taken: float = player.mana.add(AbilityTuning.MANA_ORB_AMOUNT, &"orb")
			return "Orbe de mana (+%d)" % int(roundf(taken))
		EncounterDefinition.Reward.UPGRADE:
			return _grant_upgrade(player, StringName(value), claim_key)
		EncounterDefinition.Reward.HEAL:
			var health := player.get_node_or_null("Health") as Health
			if health != null:
				health.increase_health(int(value))
			return "Recuperacao (+%d vida)" % int(value)
	return ""


## Melhoria de uso unico (p.ex. Expansao Arcana): MESMO caminho do pickup existente (perfil permanente + carta de uso
## unico na reserva). Se o perfil ja a encontrou/consumiu, paga o orbe de mana alternativo (uma vez por run).
static func _grant_upgrade(player: Node, upgrade: StringName, claim_key: String) -> String:
	var profile := Globals.current_profile()
	var name_text := UpgradeCatalog.display_name(upgrade)
	if profile.is_found(upgrade) or profile.is_consumed(upgrade) or profile.is_spot_claimed(claim_key):
		var taken: float = player.mana.add(AbilityTuning.MANA_ORB_AMOUNT, &"orb")
		return "Orbe de mana (+%d): %s ja obtida" % [int(roundf(taken)), name_text]
	if UpgradeCatalog.applies_on_collect(upgrade):
		# RC11: capacity upgrade: applied at once (no deck slot, no hold); the HUD gets the new unit through the pool signal
		var run := Globals.current_run()
		var done := UpgradeActivation.collect(upgrade, claim_key, run, profile, Globals.save_profile)
		if done != UpgradeActivation.Result.DONE:
			return SAVE_FAILED_TEXT
		return UpgradeCatalog.gain_text(upgrade)
	CardReward.find_single_use(upgrade, claim_key)
	if Globals.save_profile() != OK:
		profile.found.erase(String(upgrade))
		return SAVE_FAILED_TEXT
	if player.run_cards != null:
		player.run_cards.acquire(upgrade)
	return "Melhoria: %s" % name_text


static func _grant_card(player: Node, card: StringName, claim_key: String) -> String:
	var def := CardCatalog.card(card) if CardCatalog.has(card) else null
	var label := String(def.display_name) if def != null else String(card)
	if player.run_cards != null:
		var result: int = player.run_cards.acquire(card)
		if result == RunCardState.Result.FULL:
			CardReward.send_to_collection(card, claim_key)  # inventario cheio: vai para a colecao, nao se perde
			return "%s (enviada para a colecao)" % label
	CardReward.unlock(card, claim_key)
	return "Carta: %s" % label


static func describe(kind: EncounterDefinition.Reward, value: String) -> String:
	match kind:
		EncounterDefinition.Reward.CARD:
			return "carta %s" % value
		EncounterDefinition.Reward.MANA_ORB:
			return "orbe de mana"
		EncounterDefinition.Reward.HEAL:
			return "cura %s" % value
		EncounterDefinition.Reward.UPGRADE:
			return "melhoria %s" % value
	return "nenhuma"
