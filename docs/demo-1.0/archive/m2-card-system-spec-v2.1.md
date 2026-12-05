> **ARQUIVADO — SUBSTITUÍDO PELO M3 DO ROADMAP V2.2 ([`../m3-cards-mana-inventory/spec.md`](../m3-cards-mana-inventory/spec.md)).** Os fatos da §1 (como o código funciona) continuam verdadeiros e foram reaproveitados lá. **Contradições com a V2.2 (não implementar):** cartas como "pente" de N usos e descarte ao esgotar (§3, §4.5–4.6, §4.10), compra manual sem tiragem (§4.4), capacidade 12 com upgrade +2 (§4.2), devolução só se intacta (§4.7), Transformação como carta (§1/§4.5). Foi mantido o que ainda inspira o M3: invariante de não duplicação, loot com capacidade, persistência entre salas, `save_version` e migração.

# Marco 2 — Card System 2.0: estado atual e proposta de regras

Status: **proposta — nada implementado**. Valores (12 / 3) são hipóteses de playtest. Decisões: D-07 a D-14 em [../decisions.md](../decisions.md).

## 1. Como funciona hoje (lido no código)

| Estrutura | Arquivo | Persistência | Papel real |
|---|---|---|---|
| `CardConfig` (+ `CardDataProjectile/Health/Transformation`) | `cards/configs/definitions/` + `cards/configs/*.tres` | asset | **definição** — já separada do estado ✔ |
| `DeckCardItem {card_config, quantity}` | `cards/deck_card_item.gd` | dentro do save | pilha agrupada por quantidade |
| `SavedGame.cards_owned` | `user://user_data.tres` | permanente | **coleção** (inclui todo loot já coletado, para sempre) |
| `SavedGame.deck_cards` | idem | permanente | baralho montado no lobby (`DeckBuilder`, limite 20 com verificação defeituosa) |
| `CardHand.deck_cards` | runtime | **não** | cópia do baralho, recriada a cada `Player._ready()` |
| `CardHand.cards` | runtime | não | mão: até 3 `Card` (nó de UI), incluindo a carta básica |
| `Card.current_usage` | runtime | não | **cada carta é um "pente" de N usos** (`MaxCardUsage`: fogo 7, água 10, básica 9 999 999) |
| `Inventory.items` (`InventoryItem`) | `user://inventory_data.tres` | permanente | itens genéricos; o `item_id` impede que o item reapareça no mapa |

Regras atuais observadas:

* **Compra aleatória**: `Q` compra uma carta aleatória do baralho se a mão tiver < 3 — e **custa 1 de vida** (`player.gd:128-131`). Ao entrar numa
  cena, 2 cartas são compradas automaticamente.
* **Carta básica** ("Tiro Básico", usos infinitos) é criada **só quando a mão está vazia** e ocupa 1 dos 3 slots.
* Cartas de **Vida** e **Transformação** são usadas **ao serem selecionadas** (não precisam de disparo).
* Ao trocar de cena, o `Player` é recriado e o baralho volta **completo** a partir do save ⇒ **não existe escassez entre salas**.
* Loot de carta: vai para `cards_owned` (permanente) **e** para o baralho da partida atual; nunca é recusado (sem limite).
* Coleta de item é permanente via `item_id` — não há distinção entre "pegou nesta partida" e "pegou alguma vez".
* Dois arquivos de save, sem número de versão.

## 2. Modelo proposto (aditivo, preserva os Resources)

Três níveis, separando definição × estado:

| Nível | Tipo | Onde vive | Para a demo |
|---|---|---|---|
| **Definição** | `CardConfig` (inalterado; campos novos opcionais: `Description`, `Rarity`) | `.tres` | — |
| **Coleção** | `SavedGame.cards_owned` (reaproveitado) | save permanente | o que o jogador já desbloqueou; na demo = cartas iniciais + encontradas |
| **Inventário da partida** | novo `RunCardInventory` (Resource): `capacity`, `reserve: Array[DeckCardItem]`, `hand: Array[CardSlot]` | `user://run_state.tres` (salvo ao mudar de sala) | o recurso escasso |
| **Mão ativa** | `hand`: 3 `CardSlot {card_config, uses_left}` | dentro do `RunCardInventory` | o que está "na mão" |

A lógica de regras fica em `RunCardInventory` (Resource puro, **testável sem cena**). `CardHand` passa a ser só a **visualização** da mão.

## 3. Fluxo das cartas

```mermaid
flowchart LR
    subgraph Permanente
      COL[Coleção<br/>SavedGame.cards_owned]
    end
    subgraph Partida["Partida (RunCardInventory, capacidade 12*)"]
      RES[Reserva<br/>agrupada por carta x qtd]
      HAND[Mão ativa<br/>3 slots*]
    end
    BASIC((Ataque básico<br/>infinito, fora da capacidade))
    PREP[Preparação<br/>lobby / Lilia] 
    COL -->|escolher até a capacidade| PREP --> RES
    LOOT[Loot no mapa] -->|há espaço| RES
    LOOT -.->|cheio: fica no chão + aviso| LOOT
    LOOT -->|1ª vez| COL
    RES -->|jogador escolhe (pausado)| HAND
    HAND -->|devolver se intacta*| RES
    HAND -->|usar: -1 uso; 0 usos ⇒ descartada| GONE[(Consumida)]
    HAND -. vazia/selecionada esgotou .-> BASIC
    UPG[Upgrade de capacidade] -->|+2*| Partida
```
`*` = valores/regras a validar em playtest.

## 4. Regras propostas

1. **Capacidade** = reserva + mão (contando cartas, não usos). O ataque básico **não** ocupa capacidade nem slot (ver D-01).
2. **Upgrade** aumenta a capacidade (+2 por item; 1–2 upgrades no Mundo do Vazio). Nunca reduz.
3. **Transferência** reserva → mão move **a mesma unidade** (quantidade da reserva −1, slot ocupado). Nunca duplica: invariante testada
   `reserva + mão + consumidas = coletadas + iniciais` em toda operação.
4. **Seleção manual** substitui a compra aleatória e o custo de vida do `Q` (D-08). Slot vazio fica vazio até o jogador escolher.
5. **Uso**: projétil consome 1 uso por disparo (como hoje); Vida só consome se curou (como hoje — `increase_health` retorna `false` com vida cheia);
   Transformação consome ao ativar. **Ativação inválida/cancelada não consome** (vida cheia, disparo bloqueado por pausa/diálogo, transformação já ativa).
6. Carta com 0 usos é descartada da mão; a seleção volta para o ataque básico.
7. **Devolução** mão → reserva: só se a carta estiver **intacta** (todos os usos) — evita pilhas com usos fracionados e "recarga" gratuita (D-10).
8. **Loot**: entra na reserva se houver capacidade; senão **permanece no chão** (o item não é marcado como coletado) e aparece o aviso
   "Inventário cheio" com opção de abrir o inventário e descartar algo. Primeira coleta de uma carta também a registra na coleção.
9. **Duplicatas** agrupadas por `card_config` na reserva (`DeckCardItem`). Na mão, cada slot é uma unidade.
10. **Esgotamento** é permitido: com reserva e mão vazias o jogador segue com o ataque básico.
11. **Gerenciamento** em interface dedicada (`Tab`/`I`), **pausando** o jogo (hipótese; alternativa: câmera lenta — D-11). Troca entre os 3 slots
    da mão por `1-3`/roda do mouse **sem** pausa.
12. **Persistência entre salas**: o estado da partida é salvo ao entrar em cada sala ⇒ escassez real.
13. **Derrota** (D-12, recomendação): recomeça a sala atual com o inventário **como estava ao entrar nela**.

## 5. Saves e migração

* `SavedGame` ganha `save_version: int` (ausente ⇒ 0). Migração 0 → 1: `deck_cards` antigo vira a **carga inicial sugerida** na preparação;
  `cards_owned` continua a coleção. Nada é apagado.
* `run_state.tres` é novo; ausente ⇒ "sem partida em andamento".
* `inventory_data.tres`: itens de carta passam a ser registrados por partida (o `item_id` coletado vai para o `run_state`), chaves continuam como hoje.
* Testes com **saves antigos reais** como fixtures (copiar `default_user_data.tres` + um save com loot) — carregar, migrar, comparar.

## 6. Testes exigidos (gdUnit, sem cena, sobre `RunCardInventory`)

capacidade (adicionar até o limite; 13ª recusada) · transferência (reserva↔mão, sem duplicar; invariante) · consumo (uso, esgotamento, descarte,
volta ao básico) · inválidas não consomem (vida cheia, pausa, transformação ativa) · inventário vazio · inventário cheio + loot recusado e mantido
no mapa · duplicatas agrupadas · upgrade (+2, nunca reduz, efeito imediato) · persistência (salvar/carregar `run_state`, troca de sala) ·
migração de save v0. Cenários: loot com inventário cheio; troca de sala mantendo a escassez; derrota restaurando o estado da sala.

## 7. Pontos para avaliar no playtest

frequência de loot (meta inicial: ~1 carta por encontro, + 2–3 garantidas antes do chefe) · escassez (o jogador deve chegar ao chefe com 4–8 cartas)
· capacidade 12 vs 9 · mão 3 vs 4 · pausa vs câmera lenta · devolução permitida ou não · consequência da derrota.
