# Pontos de recuperação e procedimentos

## O que existe

| Recurso | Local | Conteúdo / verificação |
|---|---|---|
| Cópia completa do projeto (inclui `.git`, `.godot`, não rastreados) | `<BACKUPS>\omdc-pre-fase0-20261202\full-copy` | robocopy: 25.892 arquivos, 0 falhas |
| Manifesto SHA-256 | `…\manifest-sha256.txt` | 11.377 linhas (tudo exceto `.godot`); `sha256sum -c` da cópia → **exit 0** |
| Patch das alterações rastreadas | `…\tracked-changes.patch` (793 KB, `git diff --binary`) | 18 arquivos |
| Lista de não rastreados | `…\untracked-list.txt` | 151 arquivos |
| `git status` / `HEAD` | `…\git-status.txt`, `…\git-head.txt` | HEAD `f71389d` |
| Cópia do `project.godot` de trabalho | `…\project.godot.orig-working` | idêntica à atual |
| Ref git | `refs/backup/pre-fase0` = `13e9f4b14d1da93535456eb298025335fd345904` | commit de `git stash create` (alterações rastreadas, sem tocar a árvore) |
| Config do Claude Code | `<BACKUPS>\claude-config-pre-fase0-20261202\` | `claude.json`, `settings.json`, `installed_plugins.json` |

Nada disso foi (nem deve ser) apagado sem autorização. Espaço no disco D: ~58 GB livres no momento do backup.

## Cenários

**A. Desfazer UMA alteração desta etapa** (ex.: só o patch do MCP)
```powershell
Copy-Item "<BACKUPS>\omdc-pre-fase0-20261202\full-copy\addons\godot_mcp\plugin.gd" `
          ".\addons\godot_mcp\plugin.gd" -Force      # volta ao listen(PORT) inseguro — só para diagnóstico
```

**B. Remover todo o ferramental novo** (mantém o jogo como estava)
```powershell
Remove-Item -Recurse -Force .\addons\gdUnit4, .\tests, .\tools, .\docs\ai-dev-environment, .\.claude, .\CLAUDE.md, .\.gdlintrc
```
(e apagar a linha `.claude/settings.local.json` de `.git/info/exclude`).

**C. Restaurar o projeto inteiro ao estado de antes da Fase 0** (preservando o atual primeiro)
1. Fechar o Godot.
2. Salvar o estado atual: `robocopy . <BACKUPS>\omdc-antes-do-restore /E`.
3. `robocopy "<BACKUPS>\omdc-pre-fase0-20261202\full-copy" . /E` (sem `/MIR`, para não apagar nada).
4. Conferir: `cd` na pasta e `sha256sum -c ..\manifest-sha256.txt --quiet` (diferenças esperadas apenas em arquivos que você tenha mudado depois).

**D. Recuperar só as alterações não commitadas (rastreadas)** em outro clone
`git apply tracked-changes.patch` ou `git stash apply 13e9f4b14d1da93535456eb298025335fd345904`.

**E. Voltar a configuração do Claude Code / MCP** — ver `mcp-and-dependencies.md` §2 (Rollback).

**F. Se o jogo parecer "estranho" após abrir no Godot**: o editor reserializa `.tscn/.tres`; compare com
`git diff` e com o manifesto antes de confiar. Nunca aceite um commit automático desse ruído.

## Regras
- Backups só são apagados por decisão explícita do usuário.
- Sem `git push`, `reset --hard`, `checkout -- .`, `clean -fd` sem autorização.
- Antes de qualquer lote grande de edições: confirmar que `refs/backup/pre-fase0` e a pasta de backup existem.
