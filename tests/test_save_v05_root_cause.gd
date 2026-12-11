## Save V0.5 - reproducao da causa raiz: "Novo jogo comeca com todas as cartas desbloqueadas".
## Hipotese confirmada por estes testes: o MODO DE INICIO da partida (Globals.start_mode) nao depende do perfil. Em
## builds de debug (editor e a APK de playtest, exportada com --export-debug) o padrao era DEV_DECK, que entrega o
## baralho de playtest inteiro (AbilityTuning.playtest_deck) mesmo com um perfil recem-criado.
extends GdUnitTestSuite

var _saved_reserve: bool
var _saved_profile: PlayerProfile
var _saved_run: RunState


func before_test() -> void:
	_saved_reserve = Globals.playtest_reserve
	_saved_profile = Globals.profile
	_saved_run = Globals.run


func after_test() -> void:
	Globals.playtest_reserve = _saved_reserve
	Globals.profile = _saved_profile
	Globals.run = _saved_run


func _all_cards(build: Dictionary) -> Array:
	var out: Array = []
	for id in build["hand"]:
		if id != &"":
			out.append(id)
	out.append_array(build["reserve"])
	return out


func test_boot_default_is_the_real_collection_even_in_a_debug_build() -> void:
	# o que um jogador comum (sem variavel de ambiente nem argumento) recebe ao abrir o jogo
	assert_bool(OS.get_environment("OMDC_START_MODE") == "").is_true()
	assert_bool(Globals._dev_deck_default()).is_false()


func test_fresh_profile_started_with_the_boot_default_owns_only_the_basic_card() -> void:
	Globals.playtest_reserve = Globals._dev_deck_default()  # o estado de um boot real
	Globals.profile = PlayerProfile.create_new(1)
	var cards := _all_cards(Globals.starting_build())
	assert_array(cards).contains_exactly([&"basic"])


func test_every_extra_card_comes_only_from_the_profile() -> void:
	Globals.playtest_reserve = false
	Globals.profile = PlayerProfile.create_new(1)
	assert_array(_all_cards(Globals.starting_build())).contains_exactly([&"basic"])
	Globals.profile.unlock_card(&"fire", "")
	assert_array(_all_cards(Globals.starting_build())).contains_exactly_in_any_order([&"basic", &"fire"])
