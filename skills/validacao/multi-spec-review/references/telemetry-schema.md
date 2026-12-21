# Schema da note de telemetria global (projeto `scrapforge`)

Escrita **exclusiva do orquestrador** multi-spec-review ao fim de cada review (RN-13).
Agents **nunca** escrevem neste projeto via `saga_writes`.

## Projeto saga

| Propriedade | Valor |
|---|---|
| Nome | `scrapforge` (fixo) |
| Tags | `["multi-spec-review", "telemetry"]` |
| Lifecycle | Persistente, acumulativo, **nunca** arquivado nem limpo no cleanup |

Criar com `project_create` se nao existir. Consultar convencoes em
/scrapforge:saga-session secao Registro de Colecoes.

## Note por execucao

```
title: "telemetry:{repo_avaliado}:{timestamp}"
type: "metrics"
```

## Conteudo (JSON)

```json
{
  "timestamp": "ISO 8601",
  "repo": "repositorio avaliado",
  "review_project": "review:{repo}:{timestamp}",
  "consumption": {
    "pack_tokens": 0,
    "pack_sections": {
      "diff": 0,
      "files": 0,
      "deps": 0,
      "tests": 0,
      "config": 0,
      "di_map": 0
    },
    "budget_actions": ["diff-first"],
    "agents": {
      "reviewer-qa": {
        "turns": 1,
        "exceptional_reads": 0
      }
    }
  },
  "limitations": [
    {
      "agent": "reviewer-qa",
      "file": "path/arquivo.ts",
      "reason": "texto livre do agent",
      "category": "di-dinamico"
    }
  ]
}
```

## Classificacao de `category` (mecanica no orquestrador)

| Palavras-chave em `reason` | category |
|---|---|
| dinamico, template string, runtime | `di-dinamico` |
| externo, node_modules, lib | `dependencia-externa` |
| pack, ausente, nao expandido | `fora-do-pack` |
| leitura, limite, 3 usos | `leitura-esgotada` |
| (fallback) | `outro` |

## Extensao da note `metrics:review-summary` (projeto review)

Campos adicionais no JSON vigente: `pack_tokens`, `pack_sections`, `budget_actions`,
e por agent: `turns`, `exceptional_reads`, `limitations_count`.
