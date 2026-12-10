class_name RankingService
extends RefCounted
## Fronteira com o ranking online da demo. **Nao existe backend, contrato de API nem endpoint**: a dependencia externa
## esta
## documentada em OMDC_Menu_Implementation_Report_V02.md. Este servico devolve estados honestos; nunca inventa
## pontuacoes.
## Quando houver backend, so `fetch()` muda (HTTPRequest + validacao); o painel ja trata todos os estados.

enum State { LOADING, UNAVAILABLE, ERROR, EMPTY, OK }

## Vazio = servico nao configurado. NAO preencher sem contrato (ver relatorio).
const ENDPOINT := ""

var state := State.LOADING
var entries: Array[Dictionary] = []  # {rank:int, name:String, score:int} (so quando OK)
var message := ""


func is_configured() -> bool:
	return ENDPOINT != ""


## Resolve o estado e chama `done` (Callable(service)). Sem rede configurada: UNAVAILABLE de imediato (sem atraso
## artificial).
func fetch(done: Callable) -> void:
	state = State.LOADING
	if not is_configured():
		state = State.UNAVAILABLE
		message = "O ranking global ainda não está disponível nesta versão (serviço online não configurado)."
	done.call_deferred(self)
