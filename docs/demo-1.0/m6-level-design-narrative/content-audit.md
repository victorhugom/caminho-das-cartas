# Mundo do Vazio — auditoria de conteúdo orientada à produção (2026-12-04)

> Nota V2.2 (2026-12-04): auditoria escrita na numeração V2.1. Correspondência atual em [../roadmap.md](../roadmap.md) §0 (este diretório é o **M6**). Os fatos descritos continuam válidos; a "reformulação de arte" foi substituída pela adequação cromática (M2).

Fonte: leitura de cenas/scripts/recursos (não jogado nesta sessão). Contagens por `grep` nas `.tscn`.

## Fluxo real hoje

`gui/landing.tscn` → loading → `levels/lobby.tscn` (Lilia, escolha de cartas) → porta → `levels/main.tscn` (mundo aberto do Vazio)
↔ `dungeons/dungeon_1..4.tscn` (santuários, chaves) → alavanca abre a arena → **VoidBoss** em `main.tscn` → mensagem da Lilia + "fim da demo".
Morte → tela de morte → lobby (**nada é resetado**).

## Classificação

| Conteúdo | Estado | Classe | Observação |
|---|---|---|---|
| Lobby + Lilia + escolha de cartas | funcional | **Polimento** | vira a "preparação da partida" (D-14) |
| `main.tscn` overworld: 41 EnemyEye, 65 TriEye, 9 cartas, 1 chave, 4 portas | funcional, grande (~720 KB) | **Reformulação** (ritmo) | 106 inimigos sem progressão clara; fluxo de aprendizado inexistente |
| Dungeons 1–4 (chave + alavanca + carta + mensagem cada) | funcionais | **Polimento/reformulação** | d2 e d3 dão a mesma carta (terra); d4 sem `requires_key` (abre sem 4 chaves — bug) |
| EnemyEye (à distância, HP 3) | pronto | **Pronto** (ajustar após mira 360) | visão bloqueada por paredes já existe |
| EnemyTriEye (corpo a corpo, HP 3) | pronto | **Pronto/polimento** | |
| VoidBoss (HP 50, giro, tentáculos, golpe) | funcional | **Reformulação** | sem fases, sem barra de vida (arte existe e não é usada), rolagem de ataque a cada quadro, `super_attack()` vazio, recompensas "escondidas" interagíveis antes da morte |
| Transformação Salsicha (guardião) | funcional | **Polimento** | é a recompensa narrativa pós-chefe |
| Elementos (água/terra/fogo/ar) | só visual | **Decisão** | `hurt_box.gd` ignora o elemento |
| Chaves | funcionais | **Reformulação** | nunca consumidas; somam entre mortes |
| Morte/reinício | funcional | **Reformulação** | saves nunca resetam; itens reaparecem e duplicam |
| Pausa / configurações | pausa básica | **Produzir** configurações | `M` muta sem desmutar |
| Final do mundo | mensagem dos devs | **Produzir** | sem tela de conclusão |
| Diálogos | 5 usados + 2 sem uso (`lilia_message2/3`) + inline nas dungeons | **Polimento** (texto/revisão) | erros: "Aguá", "A vazio", "sózinho", linha vazia em d3 |
| Áudio | 34 arquivos; música + ambiência globais; SFX de todos os atores | **Polimento** | sem música de chefe; 3 arquivos sem uso |
| Arte | tileset 32 px do Vazio, inimigos, chefe, props, cartas | **Adequação cromática por palette swap (M2 V2.2; sem redesenho)** | barra do chefe sem uso; pacotes externos de baralho parecem não usados |
| Tutorial | inexistente (só lista de comandos no HUD) | **Produzir** | |
| Inputs duplicados | `Q` = comprar + especial; RMB/Shift = esquiva + bloqueio | **Corrigir** (M1/M3 V2.2) | |

## Diálogo canônico existente (texto literal)

Lobby — Lilia: "Olá maguinho, vai se aventurar?" · "Não vá sozinho, o futuro é incerto" · "Você quer tirar as cartas?" ·
gatilho: "Ei maguinho, não vá sózinho venha aqui e deixe eu ver seu futuro".
Overworld — "No pé da estátua tem uma chave que te dará acesso aos santuários." · "E uma carta que vai te dar poder para superar os obstáculos."
Dungeons — d1: "Ache o caminho, nobre e vulgar." / "Lá estarão as provações, Terra, Aguá, Fogo e Ar." · d2: "Sob os santuários você deve marchar." /
"E não se afastar se a morte o encontrar." "A vazio lhe trará um ser familiar e a luz do sol vai sempre o guiar." · d3: "Por vezes o caminho vai
tentar te enganar. Mal pode ser bom e errar é acertar." · d4: "Por provações ira passar, vagando sem parar." / "Vai seguir e a porta abrir mesmo se o
medo dominar. O caminho vai se revelar."
Pós-chefe — "Você conseguiu!" · "Agora que está com seu guardião pode passar pelas provações." · "Terra, Agua, Fogo e Ar." · devs: "Esse jogo é feito
por dois meninos. Esse é o fim da demo." · "Obrigado por jogar."
Sem uso — "Ache o caminho nobre e vulgar. Lá estarão as provações da terra, agua, fogo e ar." · "Algo oculto e bestial deve aflorar e só então a
glória alcançar. O caminho vai se revelar."

## Perguntas narrativas (respostas suas; nada será inventado)

1. Quem é o chefe do Vazio (a criatura "salsicha"/tentáculos) e qual a relação com o guardião-salsicha que o maguinho recebe? O chefe **vira** o guardião?
2. O que a animação estabelece sobre o maguinho pegar a carta (`media/Anim 1/maguinho pegando a carta`) — é a introdução da demo?
3. Quem é Lilia (vidente/tarô?) e qual o papel dela depois do Vazio?
4. "O ser familiar" (d2) = o guardião? "A luz do sol vai sempre o guiar" refere-se a quê?
5. A demo termina no Vazio com abertura para os 4 santuários elementais, ou os santuários (dungeons 1–4) **fazem parte** do Vazio?
6. Os santuários atuais usam cartas de terra/fogo/água — eles antecipam os outros mundos? Mantemos?

## Proposta de jornada (20–30 min) — HIPÓTESE para sua aprovação

| # | Etapa | Base existente | Duração |
|---|---|---|---|
| 1 | Introdução (cena curta do maguinho e a carta; Lilia) | lobby + animação | 2–3 min |
| 2 | Aprendizado integrado: mover, mirar, atirar, esquivar, escolher carta | início do overworld, reduzido e guiado | 3–4 min |
| 3 | Primeiros encontros (Eyes isolados, depois TriEye) | overworld | 4–5 min |
| 4 | Exploração + recursos: 2 santuários (não 4), cada um com uma carta e uma chave | dungeons 1 e 2 (ou as 2 melhores) | 8–10 min |
| 5 | Dificuldade crescente: grupos mistos | overworld central | 3–4 min |
| 6 | Preparação: área segura antes do chefe (mensagem, cartas garantidas, upgrade de capacidade) | perto da arena | 1–2 min |
| 7 | Chefe em 2 fases com barra de vida | VoidBoss | 3–5 min |
| 8 | Conclusão narrativa + tela de conclusão | pós-chefe | 1–2 min |

Recomendação: **cortar** de 106 para ~30–40 inimigos posicionados com intenção, e de 4 para 2 santuários na demo — qualidade > quantidade.
