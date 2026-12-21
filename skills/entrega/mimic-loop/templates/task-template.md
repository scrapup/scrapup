# Task definition — compativel com mimic-loop

Use este formato em `tasks.md` / `single-tasks.md` quando uma TF for executada via **mimic-loop** (decomposicao iterativa).

## Checkbox + grupo (opcional)

```markdown
## Grupo 1
- [ ] ST-01: Descricao curta [model: haiku]
- [ ] ST-02: Outra subtarefa [model: opus]

## Sem grupo
- [ ] ST-99: Cleanup final
```

Tag `[model: <valor>]` opcional por subtask (`haiku` | `sonnet` | `opus` | `fable`). Sem tag → modelo da TF (`**Modelo sugerido:**`) ou, na ausencia, o modelo herdado da sessao. Precedencia e regras em `SKILL.md` secao 3.3.

## Metadados na TF (secao 4.7 SDD)

- **Modo de execucao:** `mimic-loop`
- **Max iteracoes:** numero (ex.: 15)
- **Modelo sugerido:** opcional — `haiku` | `sonnet` | `opus` | `fable`; vale para as subtasks sem tag propria. Ausente → herdado
- **Projeto saga:** `exec:{repo}:{slug}` (ex.: `exec:myrepo:TF-01-01`)
- **Dependencias:** declarar `Depende de` ou ordem dos blocos `#### TF-`

## Handoff

Cada iteracao deve produzir notes tipadas (`context`, `progress`, `metrics`, `guardrail`) conforme `skills/entrega/mimic-loop/reference.md`.
