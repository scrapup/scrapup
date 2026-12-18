# Subagent — mimic-loop (modo paralelo)

Inclui todas as instrucoes de [`prompt-iteration.md`](prompt-iteration.md) com estas **regras adicionais**:

## Conflict prevention

- Nao modifiques ficheiros que nao pertencam ao teu grupo de tasks, salvo se a task o exigir explicitamente.
- Se o campo `parallel_restrictions` do Contexto JSON listar paths, **proibido** toca-los.
- Antes de editar, verifica `git status` e evita sobrepor trabalho de outro subagent no mesmo ramo.

## Coordenacao

- Usa apenas a branch/worktree atribuido pelo controlador.
- Ao terminar, regista no saga: comentario na task com prefixo `[parallel]` + ficheiros tocados + SHA do commit.

## Reporte obrigatorio

No handoff (`context`), inclui:

- `files_changed`: lista completa
- `blockers`: vazio ou impedimentos reais
- Nenhuma narrativa generica — apenas factos verificaveis.

## Contexto JSON

```json
{CONTEXT_JSON}
```
