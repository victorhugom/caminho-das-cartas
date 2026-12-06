# M8 — Polimento e publicação (V2.2)

Status: **PROPOSTA.** Escopo [V2.2]: UI/UX · game juice · áudio · acessibilidade · otimização · balanceamento final · playtests externos · auditoria técnica · exportação · preparação para o itch.io.

* A demo será lançada **futuramente em conjunto com os quatro episódios da animação**. A estratégia de marketing é conduzida **separadamente** e **não faz parte** deste escopo.
* Herda do roadmap V2.1: wireframes/`Theme`/design system (B-19..B-23), resolução-base e filtro de textura (D-21, D-22 → B-18), mixagem e volume nas configurações (B-30), playtests externos (≥ 2 rodadas, ≥ 5 pessoas novas), build Windows testada sem Godot instalado (`check_export -Boot`), limpeza da build (B-36).
* Acessibilidade e otimização: B-55 (escopo a definir; sem metas inventadas).
* Auditoria técnica: gates G1–G8, exportação (`check_export`), auditoria de segredos (M7), revisão de licenças dos assets de terceiros.
* Preparação itch.io: página, pacote, versão — só com sua aprovação; **sem publicar nada** nesta fase de planejamento.
* Critérios de aceite: roadmap §6.

## Revisão do HUD e da interface de cartas (D-92, registrada no encerramento do M3)
O HUD do M3 é funcional e foi **aprovado provisoriamente** (sem reformulação artística no M3). O M8 inclui uma revisão de: **direção visual**, **hierarquia de informações**, **consistência das cartas** (HUD, tela de deck em leque, tiragem, orbital), **feedbacks** (mana insuficiente, cooldown, seleção, recusa, encaixe) e **animações**. Entradas conhecidas: textos de 10 px que invadem a carta no leque; sobreposição do HUD com o painel de mana; `Tiro: <carta>` provisório; a barra de transformação nasce funcional no M5 e é refinada aqui.

