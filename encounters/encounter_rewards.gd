class_name EncounterRewards
extends RefCounted
## Entrega da recompensa de um encontro/area (Sprint 09C) usando SOMENTE os mecanismos que ja existem:
## carta = RunCardState.acquire + CardReward.unlock (colecao permanente), orbe de mana = AbilityTuning.MANA_ORB_AMOUNT,
## cura = Health.increase_health. Nenhuma regra de economia nova. A chave `claim_key` garante UMA entrega por run.

const SUPPORT_IDS: Array[String] = ["xama_t1"]


## Devolve o texto mostrado ao jogador ("" = nada entregue, p.ex. ja entregue antes).
static func grant(
	player: Node, kind: EncounterDefinition.Reward, value: String, claim_key: String, world: WorldState
) -> String:
	if kind == EncounterDefinition.Reward.NONE or world == null or not world.claim(claim_key):
		return ""
	match kind:
		EncounterDefinition.Reward.CARD:
			return _grant_card(player, StringName(value), claim_key)
		EncounterDefinition.Reward.MANA_ORB:
			var taken: float = player.mana.add(AbilityTuning.MANA_ORB_AMOUNT, &"orb")
			return "Orbe de mana (+%d)" % int(roundf(taken))
		EncounterDefinition.Reward.HEAL:
			var health := player.get_node_or_null("Health") as Health
			if health != null:
				health.increase_health(int(value))
			return "Recuperacao (+%d vida)" % int(value)
	return ""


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
	return "nenhuma"
