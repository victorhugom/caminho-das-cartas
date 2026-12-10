class_name MenuTransition
extends Node
## Transicao "limiar" do Novo jogo/Continuar. UM controlador: bloqueia input (o MainMenu consome tudo), reduz a
## interface,
## intensifica a luz magica, aproxima os personagens (o elemento narrativo central), abaixa a musica e escurece ate a
## cena
## seguinte. Nao cria cenas, dialogos nem acontecimentos. Reducao de movimento: so um escurecimento curto.

signal finished

const DUR_UI := 0.7
const DUR_LIGHT := 1.7
const DUR_BLACK := 0.7
const BLACK_AT := 1.1

var _tween: Tween


func play(menu: MainMenu) -> void:
	var motion := MenuSettings.motion_on()
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	var fade := menu.fade
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	GlobalAudio.stop(1.4 if motion else 0.3)
	if not motion:
		_tween.tween_property(menu.column, "modulate:a", 0.0, 0.0)
		_tween.tween_property(menu.title_rect, "modulate:a", 0.0, 0.0)
		_tween.tween_property(fade, "color:a", 1.0, 0.25)
		_tween.chain().tween_callback(finished.emit)
		return
	var ease_t := Tween.TRANS_SINE
	_tween.tween_property(menu.column, "modulate:a", 0.0, DUR_UI).set_trans(ease_t)
	_tween.tween_property(menu.world_label, "modulate:a", 0.0, DUR_UI)
	_tween.tween_property(menu.title_rect, "modulate:a", 0.0, DUR_UI + 0.3)
	_tween.tween_method(menu.backdrop.set_light_boost, 0.0, 1.0, DUR_LIGHT).set_trans(ease_t).set_ease(
		Tween.EASE_IN_OUT
	)
	_tween.tween_method(menu.backdrop.set_focus_zoom, 0.0, 1.0, DUR_LIGHT + DUR_BLACK).set_trans(ease_t)
	_tween.tween_method(menu.backdrop.cards.set_intensity, 1.0, 0.0, DUR_UI + 0.2)
	_tween.tween_property(fade, "color:a", 1.0, DUR_BLACK).set_delay(BLACK_AT).set_trans(ease_t)
	_tween.chain().tween_callback(finished.emit)
