## Open-world fase 0: the loading screen handles every status of the threaded load (it used to freeze forever on
## THREAD_LOAD_INVALID_RESOURCE) and falls back to the lobby once, never in a loop.
extends GdUnitTestSuite


func test_every_status_has_an_outcome_and_invalid_or_failed_are_failures() -> void:
	assert_int(LoadingScreen.outcome_for(ResourceLoader.THREAD_LOAD_IN_PROGRESS)).is_equal(LoadingScreen.Outcome.WAIT)
	assert_int(LoadingScreen.outcome_for(ResourceLoader.THREAD_LOAD_LOADED)).is_equal(LoadingScreen.Outcome.CHANGE)
	assert_int(LoadingScreen.outcome_for(ResourceLoader.THREAD_LOAD_FAILED)).is_equal(LoadingScreen.Outcome.FAILED)
	# the status that used to be silently ignored
	assert_int(LoadingScreen.outcome_for(ResourceLoader.THREAD_LOAD_INVALID_RESOURCE)).is_equal(LoadingScreen.Outcome.FAILED)
	assert_int(LoadingScreen.outcome_for(99)).is_equal(LoadingScreen.Outcome.FAILED)  # an unknown value never means "wait"


func test_a_failed_scene_falls_back_to_the_lobby_once_and_then_gives_up() -> void:
	assert_str(LoadingScreen.fallback_after_failure("res://levels/world/region_02_primeiro_contato.tscn", false)).is_equal(
		LoadingScreen.FALLBACK_SCENE
	)
	assert_str(LoadingScreen.fallback_after_failure("res://levels/world/region_02_primeiro_contato.tscn", true)).is_equal("")
	assert_str(LoadingScreen.fallback_after_failure(LoadingScreen.FALLBACK_SCENE, false)).is_equal("")  # no loop on the lobby


func test_a_path_that_does_not_exist_reports_a_non_loading_status() -> void:
	var path := "res://levels/nao_existe_open_world.tscn"
	var error := ResourceLoader.load_threaded_request(path)
	var status := ResourceLoader.load_threaded_get_status(path)
	for i in 120:  # the worker thread needs a moment to find out
		if status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			break
		await await_idle_frame()
		status = ResourceLoader.load_threaded_get_status(path)
	# either the request is refused or the status is a failure: in both cases the screen must not wait forever
	var refused := error != OK
	assert_bool(refused or LoadingScreen.outcome_for(status) == LoadingScreen.Outcome.FAILED).is_true()
