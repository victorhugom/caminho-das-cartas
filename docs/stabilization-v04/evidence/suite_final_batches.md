# Suíte isolada em lotes (estado final V0.4, 2026-12-11)

11 lotes de 8 arquivos (88 arquivos de teste), cada lote em um processo Godot separado, APPDATA descartável, pico de RAM do Godot ~1,0-1,1 GB, memória livre mínima 1,99 GB. Nenhum aborto por memória.

| Lote | Casos | Erros | Falhas | Órfãos |
|---|---|---|---|---|
| 1 | 83 | 0 | 0 | 0 |
| 2 | 74 | 0 | 0 | 0 |
| 3 | 71 | 0 | 0 | 0 |
| 4 | 57 | 0 | 0 | 63 |
| 5 | 108 | 0 | 0 | 17 |
| 6 | 53 | 0 | 0 | 0 |
| 7 | 76 | 0 | 0 | 0 |
| 8 | 68 | 0 | 0 | 0 |
| 9 | 77 | 0 | 0 | 6 |
| 10 | 93 | 0 | 0 | 0 |
| 11 | 93 | 0 | 0 | 87 |

**Total: 853 casos, 0 erros, 0 falhas.** Os lotes 4, 5, 9 e 11 terminam com código 101 do gdUnit4: é aviso de nós órfãos (63, 17, 6 e 87), não falha de teste; não verifiquei se a execução completa anterior tinha os mesmos avisos. Não investigado a fundo.

Check de exportação (`check_export.ps1 -Boot`, exit 0): `WORLD_SMOKE_OK 9`, `REGION_SMOKE_OK 9`, `CATALOG_SMOKE_OK 6`, sem arquivos de desenvolvimento no pacote.
APK V0.4 preservada (SHA-256 c76e775e…01b5): contém as 9 plantas (`evidence/apk_v04_layouts.txt`).
Alterações de terceiros (xama_sprite_frames.tres, lobby.tscn, project.godot): hashes idênticos antes e depois.
