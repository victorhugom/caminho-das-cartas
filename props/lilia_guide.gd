class_name LiliaGuide
extends RefCounted
## What Lilia tells the player about the card system (M4.4): the permanent collection, the journey deck, newly found
## cards and the single-use power cards. Only the CONTENT lives here (a pure function of the profile, unit tested);
## the greeting lines are the authored ones in `lilia_choose_cards_conversation.tres`. Narrative and art review: M6.


## Orientation lines, in Portuguese, for the profile as it stands.
static func lines(profile: PlayerProfile) -> Array[String]:
	var out: Array[String] = []
	var owned := profile.collection_ids().size()
	if owned <= 1 and profile.found.is_empty():
		out.append("Você só tem a carta Básica. As outras estão espalhadas pelas dungeons.")
		out.append("Cada carta que você pega entra na sua coleção e fica com você para sempre, mesmo se cair.")
	else:
		out.append("Sua coleção guarda %d carta(s). Elas não se perdem quando você cai." % owned)
		var fresh := profile.new_cards().size()
		if fresh > 0:
			out.append("Há %d carta(s) nova(s) que você ainda não examinou. Passe o mouse sobre elas." % fresh)
		if owned > PlayerProfile.JOURNEY_CAPACITY:
			var cap := PlayerProfile.JOURNEY_CAPACITY
			out.append("A cada jornada você leva até %d cartas e equipa 3 na mão: escolha com cuidado." % cap)
	if not profile.found.is_empty():
		out.append(
			"Você guarda uma carta de poder. Equipe-a, segure a tecla do slot e ela desperta. Só uma vez, para sempre."
		)
	return out


## The conversation: the authored greeting (first two lines) + the orientation + the offer to prepare the deck.
static func conversation(authored: Conversation, profile: PlayerProfile) -> Conversation:
	var conv := Conversation.new()
	var messages: Array[ChatMessage] = []
	if authored != null:
		for i in mini(2, authored.messages.size()):
			messages.append(authored.messages[i])
	var index := 0
	for text in lines(profile):
		messages.append(_message("ORIENTA_%d" % index, text, false))
		index += 1
	messages.append(_message("PREPARAR", "Quer preparar o baralho da jornada agora?", true))
	conv.messages = messages
	return conv


static func _message(id: String, text: String, can_cancel: bool) -> ChatMessage:
	var message := ChatMessage.new()
	message.message_id = id
	message.char_name = "Lilia"
	message.message = text
	message.has_cancel = can_cancel
	return message
