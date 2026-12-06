# M7 — Pontuação e ranking global online (V2.2)

Status: **PROPOSTA — nada implementado.** Pontuação é **experimental**. Decisões: D-48 em [../decisions.md](../decisions.md).

## 1. Pontuação [V2.2]
| Evento | Pontos |
|---|---|
| Inimigo comum | 100 |
| Inimigo de elite | 250 |
| Dungeon concluída | 500 |
| Chefe derrotado | 2.000 |
| HP restante ao vencer | 200 por HP |

Ordenação: **partidas concluídas têm prioridade** sobre as interrompidas por morte; **tempo** desempata. Ranking **por versão do balanceamento** (`balance_version`, M4).
Referência (cálculo meu): 4 dungeons = 2.000 + chefe 2.000 + HP (6 HP máx.) 1.200 ⇒ parte "fixa" ≈ 5.200 + abates.

## 2. Requisitos [V2.2] e como atender (PROPOSTA)
| Requisito | Abordagem |
|---|---|
| Proteção contra farming infinito | cada inimigo tem `enemy_id` estável na run e pontua uma vez; teto de pontuação possível por `balance_version` calculado dos dados de nível; sem pontos por inimigos gerados em loop |
| Validação no backend | o cliente envia **resumo da run** (versão, eventos agregados, tempo, resultado) e o servidor recalcula a pontuação e confere plausibilidade (teto, tempo mínimo, contagens ≤ nível) |
| Duplicatas | `run_id` (UUID gerado na run) como chave idempotente; reenvio devolve o resultado já registrado |
| Offline | a run termina normalmente; o resultado fica numa **fila local** e é enviado quando houver rede; ranking local sempre disponível |
| Sem credenciais privilegiadas no cliente | só chave pública/anônima com permissão de **inserir resumo** via função do servidor; leitura do ranking pública; nenhuma chave de serviço/admin no cliente nem no repositório |
| Por versão | `balance_version` na run e no índice do ranking; versões antigas ficam arquivadas |

Limite honesto: um cliente de jogo não consegue impedir 100 % de fraude; o objetivo é elevar o custo e invalidar o impossível.

## 3. Alternativas de backend de baixo custo (a avaliar — **nada contratado, nada verificado ainda**)
Critérios: custo em faixa gratuita, validação em função do servidor, limite de taxa, sem servidor próprio, privacidade/LGPD, simplicidade para um projeto indie.
Candidatos para pesquisa na etapa do M7: função serverless + banco gerenciado (por exemplo plataformas de BaaS com camada gratuita), função de borda + KV/SQL leve, e um servidor mínimo autohospedado. Preciso de sua escolha/conta (X-4) e, antes disso, verificarei termos e limites atuais de cada um — **não os assumo aqui**. O itch.io, como plataforma de distribuição, será checado quanto a recursos de placar, sem presumir.

## 4. Testes
Cálculo de pontuação (tabela acima) · ordenação (concluída > interrompida; empate por tempo) · idempotência (mesmo `run_id` 2×) · teto por versão rejeita pontuação impossível · offline: fila local persiste e reenvia · nenhum segredo no pacote (extensão de `check_export.ps1`, auditoria) · ranking separado por `balance_version`.

## 5. Metaprogressão e comparabilidade (nota de 2026-12-06, D-98/D-99; definição competitiva continua no M7)
Com o perfil permanente (upgrades, coleção, Monstro), jogadores em estágios diferentes **não são comparáveis** diretamente: na simulação M4.0b, o mesmo jogador vence de 0 % a mais de 80 % das runs conforme o perfil ([simulation-m4-0b.md §7–§8](../m4-balance-progression/simulation-m4-0b.md)). Cada run deve registrar no resumo enviado: `balance_version`, `meta_tier` (soma dos níveis de upgrade), `monster_unlocked` e o deck escolhido. Opções a decidir no M7: categorias por patamar de metaprogressão; ranking só de runs no patamar máximo; ou modo de desafio com perfil fixo. **Nada implementado; o perfil local nunca é prova para o servidor.**
