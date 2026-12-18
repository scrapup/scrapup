# mimic-loop — Contratos de dados (Saga + scripts)

Este ficheiro define schemas JSON consumidos pelo controlador, subagents e `mimic-validate.sh`. Validacao pragmatica: presenca de campos obrigatorios (via `jq`), nao JSON Schema formal.

## Notes no saga (conteudo JSON serializado)

### `guardrail` (note: type `technical`, tag `guardrail`)

| Campo | Obrigatorio | Tipo |
|-------|-------------|------|
| sign | sim | string |
| trigger | sim | string |
| instruction | sim | string |
| added_after | sim | string |
| examples | nao | array de string |
| retired | nao | boolean |
| consolidated_from | nao | array de string |

Exemplo:

```json
{
  "sign": "Check imports",
  "trigger": "Ao adicionar import",
  "instruction": "Verificar duplicados e paths canonicos.",
  "added_after": "iteracao 3 — TF-01"
}
```

### `metrics` (tag `metrics`)

| Campo | Obrigatorio | Tipo |
|-------|-------------|------|
| iteration | sim | number |
| duration_seconds | sim | number |
| result | sim | string (COMPLETE\|ROTATE\|GUTTER\|DEFER) |
| tasks_remaining | sim | number |
| tasks_completed | nao | array de string |
| guardrails_added | nao | number |
| retries | nao | number |
| summarized | nao | boolean |

### `metrics_summary`

| Campo | Obrigatorio | Tipo |
|-------|-------------|------|
| summary_range | sim | string |
| total_iterations | sim | number |
| total_duration_seconds | sim | number |
| avg_duration_seconds | sim | number |
| signals | sim | object (contagens por sinal) |
| tasks_completed | sim | number |
| tasks_remaining | sim | number |
| guardrails_added | nao | number |
| guardrails_archived | nao | number |
| total_retries | nao | number |
| trend | nao | string |

### `signal` (tag `signal`)

| Campo | Obrigatorio | Tipo |
|-------|-------------|------|
| type | sim | COMPLETE\|ROTATE\|GUTTER\|DEFER |
| evidence | sim | string |
| iteration | sim | number |
| suggestion | nao | string |

### `context` (type `context`)

| Campo | Obrigatorio | Tipo |
|-------|-------------|------|
| summary | sim | string |
| next_action | sim | string |
| blockers | nao | array de string |
| files_changed | nao | array de string |

### `blocker` (type `blocker`)

| Campo | Obrigatorio | Tipo |
|-------|-------------|------|
| description | sim | string |
| evidence | sim | string |
| attempts | sim | number |
| first_seen_iteration | nao | number |
| related_task | nao | string |

### `progress` (type `progress`)

| Campo | Obrigatorio | Tipo |
|-------|-------------|------|
| iteration | sim | number |
| summary | sim | string |
| tasks_touched | nao | array de string |
| commits | nao | array de string |

---

## Bloco de contexto JSON injectado no subagent

Montado pelo controlador e substituido em `{CONTEXT_JSON}` nos templates `prompt-iteration.md` e `prompt-parallel.md`.

| Campo | Obrigatorio | Tipo |
|-------|-------------|------|
| iteration | sim | number |
| project | sim | string |
| tasks_remaining | sim | array de `{id, group, description, model}` (`model`: `haiku`\|`sonnet`\|`opus`\|`fable`\|`null`) |
| model | nao | string — modelo efetivo da iteracao (`haiku`\|`sonnet`\|`opus`\|`fable`\|`inherited`); ver `SKILL.md` secao 3.3 |
| guardrails | sim | array de `{sign, trigger, instruction}` |
| last_signal | sim | string |
| last_metrics | nao | object |
| last_summary | nao | object |
| blockers | sim | array |
| last_context | nao | object |
| mode | nao | `sequential` \| `parallel` |
| parallel_restrictions | nao | array de string (paths) — **canal unico**: viaja dentro do bloco de contexto, nao ha placeholder separado nos templates |

---

## Retorno da iteracao (subagent → controlador)

Objeto JSON que cada iteracao devolve na resposta final do Agent tool. O controlador consome este objeto diretamente; o subagent grava o mesmo conteudo como note `signal` no saga. Ver `SKILL.md` secao 3.1 (schema) e 3.2 (precedencia entre este `signal` auto-reportado e o sinal inferido pelos scripts).

| Campo | Obrigatorio | Tipo |
|-------|-------------|------|
| signal | sim | `COMPLETE` \| `ROTATE` \| `GUTTER` \| `DEFER` |
| evidence | sim | string |
| tasks_done | sim | array de string |
| next_action | sim | string (`"none"` se COMPLETE) |
| defer_reason | nao | string (apenas quando `signal = DEFER`) |

---

## Output JSON dos scripts (flag `--json` onde aplicavel)

| Script | Saida |
|--------|--------|
| mimic-tasks.sh `list` | array `{id, line, status, group, description, model}` (`model` null quando sem tag `[model: ...]` ou invalida) |
| mimic-tasks.sh `groups` | array `{group, pending}` |
| mimic-gutter.sh `check` | `{signal, reason, evidence[], suggestion}` |
| mimic-guardrails.sh `list` | array de guardrails normalizados |
| mimic-guardrails.sh `similar` | array de grupos para consolidacao |
| mimic-retry.sh `calc-delay` | texto escalar — milissegundos |
| mimic-metrics.sh `summarize` | schema `metrics_summary` (subset) |
| mimic-metrics.sh `trend` | `{direction, detail}` |
| mimic-metrics.sh `last` | schema `metrics` ou null |

---

## Regras de validacao

- `mimic-validate.sh validate-note`: exit 0 se todos os campos obrigatorios existem; exit 1 e stdout `{"missing":["..."]}` caso contrario.
- Mais de dois campos obrigatorios ausentes: o controlador pode descartar a note (ver spec — degradacao silenciosa inaceitavel).
- `validate-context`: valida o bloco injectado no subagent (campos obrigatorios da secao "Bloco de contexto JSON injectado no subagent").
