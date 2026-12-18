# RC12 — Fechamento e entrega para playtest

Branch `feature/progression-rc12`, sem push/merge. Base da rodada RC11.2 `27186377`. Esta continuação só mexeu em **testes, ferramentas de diagnóstico e documentação**: nenhum arquivo de produção mudou desde `f199fa31` (anterior ao export da APK, 17/12 19:45).

## 1–2. Estado e alterações
Commits da continuação: `945d94c7` (sonda de órfãos), `63fd0833` (3 testes de fechamento), `e06417c3`/seguintes (imagens e relatório). Novos: `tools/diag/orphan_probe.gd`, `run_orphan_probe.ps1`, 3 casos em `tests/test_progression_rc12.gd`, este documento e evidências. Uma edição em `tools/validate.ps1` foi feita e **revertida** (ver §7).

## 3. Os órfãos adicionais (246 × 224)
Medido no mesmo ambiente (mesmo Godot 4.8 do testbed), executando as suítes com órfãos no código RC11.2 (cópia em `_tools/omdc-rc112-compare`) e no RC12 (`evidence/…`, log `rc12_orphans_rc112_subset.log` no diretório de evidências local):

| Suíte | RC11.2 | RC12 | Δ |
|---|---|---|---|
| 12 suítes comuns (decor, identidade, ambiente, etc.) | idêntico | idêntico | 0 |
| `test_world_bridges` | 59 (8 casos) | 67 (9 casos) | **+8** |
| `test_progression_rc12` (nova) | — | 9 | **+9** |
| `test_prop_animation` (nova) | — | 4 | **+4** |
| **Total do delta** | | | **+21 de 22** |

O 22º é a diferença de contagem entre o total reportado (224) e a soma por arquivo que consegui reproduzir (225 nas 13 suítes): **1 órfão permanece inexplicado** (a soma por suíte da RC11.2 completa não foi refeita; não rodei a suíte inteira de novo, como pedido).
**Origem:** os órfãos desses testes são `AmbientLight`, `AtmosphereParticles` e `CorruptionDecor` do controlador de ambiente (e o `Health`/`Group` dos testes de HUD), criados por testes que instanciam regiões reais. A sonda (`evidence/rc12_orphan_probe_*.txt`) mostra que **o mesmo código** do RC11.2 e do RC12 deixa 1/3/4 órfãos quando a região é liberada **no mesmo quadro** em que foi criada e 0 quando espera alguns quadros: trabalho adiado do controlador de ambiente. Os testes novos instanciam mais regiões (8 num caso). Não é vazamento introduzido no código de produção (em jogo a cena nunca é liberada num quadro), e nenhuma limpeza do código desta rodada foi necessária; não classifiquei nada como vazamento de produção nem limpei os 224 anteriores.
Após os 3 testes de fechamento a suíte `test_progression_rc12` passou a ter 28 casos e 18 órfãos (+9, mesmo padrão); o total da suíte completa não foi remedido.
Números separados (suíte completa da entrega, antes dos 3 testes): **1109 casos, 0 erros, 0 falhas, 246 órfãos, saída 101.** Suíte `test_progression_rc12` agora: 28 casos, 0 erros, 0 falhas, 18 órfãos, saída 101.

## 4. Evidência visual reconciliada
* A suíte tem **138** cenários (o `last-suite-summary.json` diz `total:138`). "137" e "136 FAIL" no relatório anterior eram erro meu de contagem por texto. Hoje há 139 arquivos porque criei `props_animation_region_04` depois da suíte.
* Execução: 138/138 concluídos, 0 falhas de execução.
* Comparação: **1 PASS** (`boot_landing`), **22 com baseline e diferença**, **23 só por expectativas** (`EXPECT-ONLY`), **92 sem baseline** (`NO-BASELINE`, reprovados por política; isso **não** é aprovação visual).
* Expectativas de estado: nos 138, 16 têm alguma expectativa reprovada. Rodei os mesmos 16 no RC11.2: **13 reprovam exatamente nas mesmas expectativas** (cenários desatualizados antes da RC12); **3 mudam por causa da RC12, e todas são mudanças deliberadas**: `upgrade_activation` (vitalidade +3→+1: "vitality: 12 max hp", "heals only the 3 new points"), `world_bridge_gate_01` ("gate open after") e `world_encounter_r01` ("exit portal open after"): a saída da região 01 agora também espera a carta de mana. Os três já reprovavam por outras expectativas antigas. Detalhe: `evidence/rc12_visual_assert_diff.txt`. Não alterei expectativas nem baselines.
* Braseiros: **iluminação animada** (a energia da luz oscila); **não** há animação da chama (sem sprite animado aprovado).
* Evidência do broto mudando de forma com câmera parada: `evidence/props_animados_regiao04_tira.png` (suficiente; não repeti).

## 5. `lobby_idle` (`state=DIFF`)
* **Estado:** o `probe_digest` do RC11.2 é **idêntico** ao do baseline; no RC12 o **único** campo que muda nos 90 quadros é `player_hp` 9→6 (o rebalanceamento pedido). Nada mais difere.
* **Imagem:** RC11.2 × RC12 diferem só numa caixa de 212×53 px no canto superior esquerdo (3396 px; a barra de vida). RC11.2 × baseline e RC12 × baseline diferem na **tela inteira** em quantidade quase igual (241 mil × 239 mil px), porque o baseline foi gerado no Godot **4.7.2** e as execuções usam o **4.8**: SSIM 0,65 é diferença de motor/baseline, presente também sem a RC12.
Conclusão: a única diferença atribuível à RC12 é a vida 9→6.

## 6. Pontes, salvamento e migração (testes `tests/test_progression_rc12.gd`)
* `test_each_obligatory_mana_card_keeps_its_bridge_open_after_death_and_a_new_journey`: para as regiões 01, 03, 04 e 05, com os cartões anteriores no perfil: ponte trancada → coleta pelo pedestal real → benefício (+1, uma vez) → salvo em disco → `end_run("death")` → nova jornada a partir do arquivo → a carta **não** reaparece → a ponte abre. A condição da ponte lê o perfil (`consumed`/`found`), não sinal da run, pedestal vivo nem saldo. Região 05: o portão do chefe **continua trancado até as 5 chaves** (requisito independente preservado).
* `test_a_failed_write_on_the_pedestal_then_a_recovered_one_leaves_exactly_one_acquisition`: escrita falha → nada concedido, pedestal continua → escrita recuperada → repetição no mesmo quadro → fecha/reabre o arquivo → **1 aquisição, +1 de capacidade, 1 spot reivindicado**.
* `test_loading_the_same_older_save_again_does_not_migrate_it_a_second_time`: carrega → salva → carrega ×3: registros, capacidade (vida 7, mana 4) e versão idênticos; sem reaplicar. Mana e vida de saves antigos legítimos já são cobertos pelos testes da rodada (teto de mana 10 preservado; carta +3 = 1 aquisição).
Resultado: 28 casos, 0 falhas.

## 7. Gates (`tools\gate.ps1 -BaseRef 27186377`, `AllowedPaths` do escopo; log `evidence/rc12_gate_direct.txt`)
Snapshot original (de outra tarefa) preservado em `_tools/omdc-gate/snapshot.orig-before-rc12-closure.json`; **não existe snapshot anterior a esta tarefa**: foi registrado um snapshot no estado atual (árvore limpa) e o escopo é coberto por `-BaseRef`. Não é evidência retroativa de pré-tarefa.

| Gate | Resultado | Causa |
|---|---|---|
| G1 escopo | **PASS** | 86 arquivos, todos dentro do escopo |
| G2 estático | **PASS** | parse/lint/format |
| G3 testes | **FAIL (infra)** | `exit=124`: o `run_tests.ps1` chamado pelo gate usa 300 s e a suíte leva ~6 min. A suíte completa foi rodada à parte: 1109/0/0 (§3). Mesmo com tempo, o gate exige saída 0 e a suíte termina em 101 (órfãos) |
| G3 infra | **FAIL** | `test_policy.mjs` #11: os **11 cenários de captura novos** (`spot_*`, `enemy_tiers_*`, `props_animation_*`) não estão classificados |
| G3 recolor | **FAIL** | atlas instalado `vegetation.png` desatualizado; **idêntico no RC11.2** |
| G4 parse | **FAIL** | mensagem `ConfigFile parse error … test_touch_layout.cfg` de um teste negativo intencional (inalterado); aparece também numa execução isolada com saída 0 |
| G5 comportamento | **FAIL** | `environment/prop_animator.gd` e `corruption_decor.gd` sem regra de cobertura em `coverage.json` |
| G6 visual | **FAIL** | 22 comparações com baseline falham; 1 de 23 passa; 92 sem baseline e sem exceção documentada. **Revisão visual/baseline pendente (decisão humana)** |
| G7 build | **PASS** | PCK sem arquivos de desenvolvimento |
| G8 limitações | **PASS** | |

Achados de ferramenta (não corrigidos, para decisão sua): `validate.ps1` monta os argumentos do gate como **array** (`@gateArgs`), o que perde os nomes `-BaseRef`/`-AllowedPaths` e faz o gate responder "no snapshot"; e junta `AllowedPaths` com vírgula numa só string. Por isso `-Mode Full -BaseRef` não funciona como documentado, e o gate foi chamado direto. Corrigir isso, dar timeout maior ao G3, classificar os cenários novos e criar regras de cobertura são **alterações de política/ferramenta de gate** e não foram feitas. Não rodei novamente a suíte completa por conta disso.

## 8. Boot do pacote (`tools\check_export.ps1 -Boot`, saída 0; `evidence/rc12_check_export_boot.txt`)
**Alvo: PCK desktop no PC, exportado pelo Godot 4.8 local.** Resultado: jogo empacotado inicializa sem erros de script/parse; catálogo carrega 6 cartas (`CATALOG_SMOKE_OK 6`); plantas das 9 regiões montam (`WORLD_SMOKE_OK 9`); entra e constrói as 9 regiões (`REGION_SMOKE_OK 9`); sem arquivos de desenvolvimento. **Isto não é teste da APK em Android.** Conferências da APK (assinatura e conteúdo) são evidências à parte.

## 9. Tiers para revisão
`evidence/tiers_region05_revisao.png` (cena inteira, zoom 2.0, luz real) e `evidence/tiers_region05_antes_depois_ampliado.png` (antes à esquerda, depois à direita). Observação visual: o tier 3 fica vermelho-quente e legível; no **tier 2 a luz clareia a própria pele do sprite (quase branca) e lava o chão ao redor**. Avaliar se isso atrapalha a leitura do combate é **revisão artística pendente**; não alterei mais nada.

## 10. APK entregue (reaproveitada; código de produção inalterado)
`O-Misterio-das-Cartas-Demo1.0-RC12-Progressao.apk` — **candidata ao playtest** — 65.665.180 bytes, SHA-256 `7009267c265020c0247e422e64eb1be9114a7790b1cc5ff3099a290d692ba0bc`. Mesmo pacote/versionCode 2/certificado e6dced4e…4839.
Drive privado (mesma pasta da RC11.2, via rclone): enviado e **verificado por download** (tamanho e SHA-256 idênticos; MD5 0a0ccd42…e111). Permissões: só o dono (sem link público, sem compartilhamento). Link privado (abre para o dono da conta): https://drive.google.com/file/d/1tHoY0AtxceH5UX1Ool76n-9YVzy47gcc/view
RC11.2 e anteriores preservadas na mesma pasta.

## 11. Pendências reais
* **Sem aparelho Android conectado:** playtest físico, toque nos pedestais e **frame time/aquecimento no Tab S9 FE pendentes**.
* Revisão artística do brilho dos tiers 2/3.
* Decisão sobre os gates: cobertura de `prop_animator`/`corruption_decor`, classificação dos cenários de captura, timeout/saída 101 do G3, baselines (Godot 4.7.2 × 4.8).
* 1 órfão do delta sem explicação; mundo contínuo e tratamento de `THREAD_LOAD_INVALID_RESOURCE` ficam como tarefas próprias.
