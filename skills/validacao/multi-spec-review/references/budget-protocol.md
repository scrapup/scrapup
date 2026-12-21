# Protocolo do questionario de orcamento (Budget Guard)

Aplicar quando `msr-budget.sh` retornar `over_budget: true` (teto default: 120k tokens, RN-02).
**Nenhuma degradacao automatica** — cada acao exige decisao do utilizador.

## Entrada

```bash
bash "$MSR_DIR/msr-budget.sh" --manifest "$PACK_JSON" [--limit 120000]
```

Saida relevante: `total`, `limit`, `sections[]`, `options[]` com `action`, `estimated_reduction`,
`applicable`.

## Loop

1. Filtrar `options` onde `applicable: true`
2. Apresentar via `AskUserQuestion` com labels: `{action} — reduz ~{estimated_reduction} tokens`
3. Incluir sempre **Prosseguir acima do teto** com custo estimado: `total x 9 agents`
4. Utilizador escolhe:
   - `diff-first` | `drop-tests` | `split-batches` | `drop-files` → aplicar via
     `msr-pack.sh --degrade <acao> [--drop-files lista]` e re-executar `msr-budget.sh`
   - Prosseguir acima do teto → registar em `budget_actions` e continuar dispatch
5. Se continuar acima do teto apos acao: reapresentar opcoes **restantes** (nao repetir acao ja usada)
6. Se nenhuma opcao reduz abaixo do teto: saidas finais = `split-batches` ou prosseguir acima do teto

## Acoes de degradacao

| Acao | Efeito |
|---|---|
| `diff-first` | Arquivos integrais viram diff com contexto (modo PR) |
| `drop-tests` | Remove secao Testes associados do pack |
| `split-batches` | Gera N packs menores; N dispatches sequenciais por lote |
| `drop-files` | Exclui arquivos indicados pelo utilizador do escopo |

## Registro

Persistir lista `budget_actions` no resumo operacional do report e na note
`metrics:review-summary` + telemetria global (`references/telemetry-schema.md`).

## Falha no `--degrade`

exit != 0: reportar stderr, reapresentar opcoes aplicaveis restantes. Nao abortar o review
salvo falha irrecuperavel do pack (RN-11).
