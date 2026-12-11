# Changelog — V0.5 Sistema de Save (2026-12-11, branch feature/save-v05)

## Corrigido
- **Novo Jogo começava com todas as cartas** (causa raiz: `DEV_DECK` era o padrão de qualquer build de debug, incluindo a APK de playtest). Agora o padrão é a coleção real em toda build; `DEV_DECK` só por opt-in explícito.
- `.bak` após Novo Jogo guardava a campanha arquivada (podia ressuscitá-la numa recuperação). Agora é realinhado.
- Cópias arquivadas de Novo Jogo (`profile.reset-*`) não se sobrescrevem mais.
- Novo Jogo agora reinicia o estado de autoload da campanha (`Globals.reset_campaign_state`: partida, perfil, modo de início).

## Adicionado
- Persistência validada das cargas pagas em `RunCardState.to_dict/from_dict` (versão 2; v1 continua carregando).
- 35 testes (`test_save_v05_root_cause`, `test_save_v05`, `test_save_v05_charges`); 1 teste antigo atualizado (`test_card_charges`).
- Sonda do fluxo real `tools/diag/save_flow_probe.ps1` + evidência.
- Documentação: `OMDC_Save_System_V05.md`, `next-stage-requirements.md`. Aviso de "superado" na doc M3 de cartas iniciais.

## Não alterado
Balanceamento, regras de morte/progressão, arte, zoom do lobby, densidade ambiental, baselines, alterações de terceiros. Sem APK nova, sem push/merge.

## Validação
Suíte completa em lotes isolados: 888 casos, 0 falhas, 0 erros (853 + 35 novos). 173 avisos de nós órfãos (iguais à V0.4), registrados à parte.
