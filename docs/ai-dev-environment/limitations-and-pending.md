# Limitações, riscos remanescentes e pendências (etapa 4)

## Ações que dependem de você

| # | Ação | Por quê | Como |
|---|---|---|---|
| 1 | **Revisar e aprovar os baselines visuais** | 4 cenários mudaram **de forma esperada** e 3 cenários são novos; não aprovei nada automaticamente | abrir `compare\report.html` / a folha de revisão; depois `run_suite.ps1 -Approve -Only card_use_and_draw,combat_attack,damage_taken,joystick_touch,health_save_max_low,health_save_max_high,touch_attack_inputs` (recusa gravar se as asserções do cenário falharem) |
| 2 | **Decidir a consolidação no Git** (7 commits, 1 opcional) e alinhar o Godot 4.7 com o dono do remoto | formato de mão única; nada foi commitado | [git-consolidation.md](git-consolidation.md) |
| 3 | Testar o joystick e o ataque em **um celular** | só há teste simulado | checklist em [joystick-validation.md](joystick-validation.md) |
| 4 | Encerrar **sessões antigas do Claude Code** quando não precisar delas | 2 processos `node` do plugin antigo (PID 14320 → sessão 18408; PID 8092 → esta sessão) continuam vivos; não provei que fossem obsoletos, então não os encerrei. Se uma dessas sessões usar as ferramentas Godot antigas, o addon **recusará** (sem autenticação) e as tentativas contam para o bloqueio de 5 falhas/min | abrir sessão nova; os processos somem quando as sessões fecham |
| 5 | Autenticar `context7`/`figma` se quiser | exigem login | `claude mcp list` |

## Limitações do que foi construído

**Segurança do MCP** — `Origin` **não** é validável em GDScript (provado); a defesa é a autenticação. O token é legível por qualquer
processo do seu usuário; sem TLS; sem rotação automática. O servidor e o addon precisam ser atualizados juntos.

**Validação visual** — baselines pixel-exatos são desta GPU (RTX 3060, driver 610.88) e Godot 4.7.2; em outro ambiente só estado exato +
SSIM (nada medido em outra GPU). A comparação é **estrita por padrão no mesmo ambiente** (um SSIM global deixou passar 135 px do HUD).
A janela aparece ~5 s por cenário (`OffScreen` não validado). Áudio não comparado. Captura de janela do SO não implementada. Cenários
usam inimigo estacionário: perseguição/navegação, chefe, `TriEye`, diálogos, chaves/portas e inventário **sem cenário**.
`landing_to_lobby` não é pixel-exato (shaders com `TIME` + carregamento assíncrono; declarado). Entradas são injetadas no motor: **não**
provam toque físico.

**Gates** — só garantem o que `coverage.json` mapeia; G1 depende de `-Snapshot` antes da tarefa; G7 inspeciona o preset "Windows
Desktop" (Web/Android receberam o mesmo filtro, não foram exportados). `export_presets.cfg` não é versionado.

**Testes** — gdUnit4 headless não transporta `InputEvent`s (o joystick usa cenário em janela para o caminho real). gdUnit4 não está
habilitado como plugin do editor. O código de saída do processo do Godot **não é confiável** neste ambiente (observado: 0 com falhas);
o runner e o gate agora leem o resumo do gdUnit.

**Migração 4.7** — nada testado em 4.3 (não instalado): "sem regressão vs 4.3" não está provado, só "funciona e é determinístico em 4.7".

## Achados do jogo (pré-existentes ou relacionados; **não** corrigidos, fora de escopo)

1. `Health.increase_health` não limita ao máximo; cada atribuição de `HealthBar.health` reconecta o sinal sem desconectar o anterior;
   `decrease_health` deixa PV negativo no dano excedente (a barra agora trata) — ver [health-bar-validation.md](health-bar-validation.md).
2. `Hud._process` rotaciona o HUD pelo ângulo do joystick (provável bug legado; coberto por teste de caracterização).
3. `props/chair.tscn` com `class_name` em script embutido; 14 `*.tmp` versionados; aviso de navegação (572 arestas sobrepostas);
   lint legado (18 avisos); 48/58 scripts fora do `gdformat`; tipagem ~1/3.
4. Com o ataque por toque corrigido, **tocar na tela fora dos botões não ataca mais no celular** (antes atacava por clique emulado):
   o ataque mobile é só pelo `AttackButton`. É o comportamento pretendido pelo layout, mas confirme em aparelho.

## Riscos remanescentes (ordem de gravidade)

1. Joystick/ataque não validados em aparelho físico (médio).
2. Migração 4.7 sem alinhamento com o dono do remoto; commit 1 é de mão única (médio).
3. Baselines presos a esta GPU (baixo; mitigado por estado exato + SSIM em outro ambiente).
4. Gate G5/G6 vermelhos até a aprovação dos baselines (intencional, não é regressão).

## Próxima etapa sugerida (desenvolvimento de funcionalidades)

O ambiente está pronto: siga o fluxo do `CLAUDE.md`. Ao entregar uma mecânica nova, inclua o cenário (com `expect`) e a regra em
`coverage.json`; antes de novas mecânicas de combate, vale cobrir o chefe e o `TriEye` com cenários.

## M4.3 (coleção permanente)

Limitações conhecidas: baselines de `deck_fan_screen`/`drag_real_mouse` divergem só pelo botão de debug "Modo:" e 2 cenários novos aguardam baseline (G5/G6 vermelhos de propósito até a aprovação); `landing_to_lobby` pode oscilar sob carga (carregamento assíncrono); `user_data.tres` ainda é gravado pelo caminho legado (`card_hand` invisível); só 6 cartas de coleção existem, o limite de 12 é validado por testes. Ver `docs/demo-1.0/m4-balance-progression/m4-3-collection.md`.

## M4.3b (consolidação)

Atualização: `landing_to_lobby` agora captura a tela de carregamento por evento de cena (`when_scene`), não por quadro fixo; baselines de `collection_panel`, `ritual_send_to_collection`, `deck_fan_screen` e `drag_real_mouse` seguem aguardando aprovação visual (painel em `_tools\omdc-review\m4-3b\index.html`; G5/G6 vermelhos de propósito até lá). Cartas comuns e chaves voltam a cada run (D-106); só cartas de uso único têm ponto único. `user_data.tres` ainda é gravado até o lote de aposentadoria do legado (`docs/demo-1.0/m4-balance-progression/legacy-retirement-plan.md`). O G8 só verifica que há um arquivo em `docs/**` na mudança: o conteúdo é responsabilidade de quem entrega.
