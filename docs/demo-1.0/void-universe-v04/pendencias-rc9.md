# Universo V04 — base RC9 e pendências de validação herdadas

## Base
- Branch: `feature/void-universe-v04`, criada a partir do commit `090fd335` (RC9).
- RC9 = UI Polish do RC8 (`d4b73d78`) + Pontes Suspensas V03. A branch `feature/void-world-bridges-v03` está no remoto
  em `090fd335` e **não recebe mais commits**: é a referência de comparação de desempenho RC9 × RC10.
- APK RC9 (debug, arm64) fora do repositório; SHA-256 `28659FD1D9B4592D5A43E2F8A6E65C13BF0636E92A25EB3CBE318EB33E3AEC52`.
- Escopo desta branch: integração do novo sistema de universo (nebulosas, estrelas, parallax).
  **A implementação visual só começa após o pacote artístico do Universo V04.**

## Pendências de validação (NÃO aprovadas)
Os testes automatizados existentes (1007 casos, percursos com cápsula de ~18×6 px, simulação de toque) **não** aprovam nenhum destes itens.

| # | Pendência | Situação | Como fechar |
|---|---|---|---|
| 1 | Pontes com o Maguinho real | não validado; testes usaram cápsula, não o corpo real | playtest humano, nas 8 pontes, retas e esquinas em L |
| 2 | Transições entre regiões (costura) | só testes pré-existentes; nenhum percurso novo com o jogador real | playtest humano nos dois sentidos |
| 3 | Navegação dos inimigos nas pontes | limitação conhecida: a malha de navegação não cobre o tablado, inimigos não perseguem sobre a ponte | decisão de design + correção da malha, depois playtest |
| 4 | Recorte da borda sul da P01 (Primeiro Contato) | defeito visual conhecido, vem da silhueta da ilha | revisão visual/correção na silhueta |
| 5 | Desempenho no Galaxy Tab S9 FE | nunca medido; RC9 é a linha de base para o RC10 | medir RC9 e RC10 no aparelho com o mesmo roteiro |

Nenhum baseline visual foi alterado.

## Achados do playtest do RC9 (2026-12-16)
- **Novo jogo abre o Lobby antigo.** `MenuFlow.FIRST_SCENE = res://levels/lobby.tscn`; só a porta do Lobby leva à Região 01 nova
  (`WorldMap.redirect`). O Lobby guarda a escolha das 3 cartas iniciais, a Lilia e o início/fim de cada run, então não é só um mapa velho.
  **Decisão do Mateos:** manter o Lobby e trocar só a arte. **Pendente: pacote de arte do Lobby no estilo do novo mapa.** Nada foi feito
  nesta frente e nenhuma arte foi inventada.
- **Splash roxa antiga** era a imagem de boot (`boot_splash/image = assets/spalshScreen.png`). Trocada por `gui/menu/assets/splash_approved.png`
  (arte azul aprovada do menu), `stretch_mode` 4 (Cover). Só configuração; nenhum arquivo de arte foi alterado. Pendente: conferir no Tab S9 FE
  (corte lateral em 16:10 e se a boot splash do Android usa a nova imagem).
