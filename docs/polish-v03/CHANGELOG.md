# Polimento de Gameplay e UX V0.3 — changelog, validação e pendências

Branch `feature/polish-v03` (a partir de `feature/android-playtest` @ 1a822cff). Commits locais, sem push/merge, **nenhum baseline aprovado**.

## Changelog (um commit por funcionalidade)
| Commit | O que mudou |
|---|---|
| 1c14444c | Drops de carta: todos usam o verso aprovado do tarot (sem nome/elemento/ícone antes de coletar), flutuação + partículas discretas (só com movimento ligado); prompt "Pegar carta"; mensagens de erro não nomeiam a carta. Probabilidades/geração intactas. |
| 94335230 | Ícone de inventário (leque de 3 versos + tecla "Tab" discreta) no lugar da caixa de texto; no Android é o botão de inventário, sem "Tab". |
| 37e95654 | Descoberta de cartas: 1ª vez = revelação (~2 s, configurável em `CardDiscoveryConfig`, Tween, arte real, "Nova carta desbloqueada" + nome, pausa o combate); carta conhecida = aviso discreto sem interrupção. Um único caminho (`CardReward`), sem repetição após salvar/carregar, sem gasto de mana/carga. |
| d294350a | Splash/legenda adaptadas ao dispositivo ("Toque na tela para iniciar" no toque; PC inalterado). |
| 3437a250 | Ganchos de áudio (`cue_if_defined`, sem arquivos fictícios); dano só em perda efetiva de vida; sacrifício do embaralhar tem evento próprio; sem voz duplicada em dano fatal. **Bug corrigido:** embaralhar antes tocava `player.hurt`. |
| 6a062d98 | Arquitetura de materialização de inimigos (`MaterializationConfig` desligada por padrão, `EnemyMaterialization`); sem sprites novos; contagem/dificuldade intactas. |
| b5ed635c | Auditoria ambiental (somente documento + capturas). |
| 0fce5b3c | Teste de integração real da descoberta; testes de "segurar" de melhorias não dependem mais da pausa da revelação. |

## Validação
- Suíte gdUnit4 completa (829 casos, sem `test_ritual_drag.gd`, que trava a suíte inteira desde antes): **0 falhas** com `%APPDATA%` limpo.
- Atenção: rodando contra o perfil real do usuário, 5 testes falham por estado do perfil salvo (`test_run_state` ×3, `test_menus_and_build`, `test_audio_system`; `test_deck_manager` depende de perfil quando isolado). Não são regressões do polimento (afirmação por execução isolada/limpa); endurecer esses testes é pendência de infraestrutura.
- `tools/check.ps1` e `policy.mjs check`: ver relatório final. Suíte visual: baselines divergentes/ausentes já existiam; **diferenças reportadas, nada aprovado**.
- Entradas de toque, multitouch e áreas seguras: **simuladas** (testes + emulador). Nenhum teste em aparelho físico.

## Pendências e limitações
- Áudio: eventos `player.hurt_voice`, `card.sacrifice`, `enemy.materialize`, `card.discover` têm gancho mas **não têm arquivo** (sem áudio entregue). Não considerar integrado. Ver `audio-integration.md`.
- Materialização: sem animação/sprite entregue; usa fade neutro e está desligada. Ver `spawn-materialization.md`.
- Revelação com `pause_combat=false` não bloqueia input do jogo além do palco (toque é cancelado no início).
- Decisão de design a confirmar: com baralho cheio, o ritual de troca mostra a carta pendente (identidade visível para decidir). Toast do pedestal ainda mostra o nome após reivindicar.
- APK V0.1 preservado (não sobrescrito). Risco registrado: renderizador por software (swiftshader) falha ao ligar um shader por limite de uniforms (`GL_MAX_FRAGMENT_UNIFORM_VECTORS`); emulador exige `-gpu host`; shader responsável não identificado; compatibilidade em aparelho real **não verificada**.
- Pasta do Drive: não há pasta sincronizada localmente; entrega fica em disco (ver relatório final).
- Ambiente: ver `environment-audit.md` (nada alterado nos mapas).
