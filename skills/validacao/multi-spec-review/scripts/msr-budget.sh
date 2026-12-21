#!/usr/bin/env bash
# msr-budget.sh — avalia o orcamento de tokens de um manifest do msr-pack.sh
# Saida (stdout): {"total": N, "limit": L, "over_budget": bool,
#                  "sections": [{"name","tokens_est","pct"}],
#                  "options": [{"action","estimated_reduction","applicable","detail"}]}
set -u -o pipefail

MANIFEST=""
LIMIT=120000

err() { echo "msr-budget: $*" >&2; }

usage() {
  cat <<'EOF'
Usage: msr-budget.sh --manifest <pack.json> [--limit 120000]
  --manifest <json>  manifest gerado pelo msr-pack.sh (pack-<ts>.json)
  --limit <n>        limite de tokens do orcamento (default: 120000)
Opcoes calculadas a partir do manifest:
  diff-first    reducao = 70% dos tokens dos arquivos integrais >=100 linhas
                (diff estimado em 30% do conteudo integral, proxy conservador)
  drop-tests    reducao = sections.tests.tokens_est
  split-batches nao reduz o total; divide em ceil(total/limit) lotes
  drop-files    reducao depende da escolha; detail lista top 5 por tokens_est
Exit codes: 0 ok | 1 manifest ilegivel/corrompido ou input invalido | 2 jq ausente
EOF
}

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --manifest) MANIFEST="${2:-}"; shift 2 ;;
      --limit) LIMIT="${2:-}"; shift 2 ;;
      -h|--help) usage; exit 0 ;;
      *) err "flag desconhecida: $1"; usage; exit 1 ;;
    esac
  done
}

preflight() {
  command -v jq >/dev/null 2>&1 || { err "jq ausente no PATH. Instale com: brew install jq (macOS) ou apt-get install jq (Linux)."; exit 2; }

  [[ -n "$MANIFEST" ]] || { err "--manifest obrigatorio."; usage; exit 1; }
  [[ -r "$MANIFEST" ]] || { err "--manifest nao e legivel: $MANIFEST"; exit 1; }
  [[ "$LIMIT" =~ ^[0-9]+$ && "$LIMIT" -gt 0 ]] \
    || { err "--limit invalido (esperado inteiro positivo): $LIMIT"; exit 1; }

  jq -e '
    (.total_tokens_est | type == "number")
    and (.sections | type == "object")
    and (.files | type == "array")
    and (.mode | type == "string")
  ' "$MANIFEST" >/dev/null 2>&1 \
    || { err "--manifest corrompido ou invalido: esperado JSON do msr-pack.sh com total_tokens_est, sections, files e mode: $MANIFEST"; exit 1; }
}

main() {
  parse_args "$@"
  preflight

  jq --argjson limit "$LIMIT" '
    .total_tokens_est as $total
    | ($total > $limit) as $over

    # Secoes na ordem do manifest, com percentual (1 casa decimal) do total
    | (.sections | to_entries
       | map({
           name: .key,
           tokens_est: (.value.tokens_est // 0),
           pct: (if $total > 0
                 then (((.value.tokens_est // 0) * 1000 / $total) | round / 10)
                 else 0 end)
         })) as $sections

    # Arquivos ativos (nao sensiveis, nao dropados) para diff-first e drop-files
    | (.files | map(select((.excluded_sensitive // false) == false
                           and (.dropped // false) == false))) as $active

    # diff-first: arquivos integrais (diff_only=false) com >=100 linhas;
    # diff estimado em 30% do integral (proxy conservador) => reducao = 70%
    | ($active | map(select((.diff_only // false) == false and (.lines // 0) >= 100))) as $big
    | ($big | map(.tokens_est // 0) | add // 0) as $bigsum
    | (($bigsum * 7 / 10) | floor) as $df_red
    | ((.mode == "validate") or (($big | length) > 0)) as $df_app

    | (.sections.tests.tokens_est // 0) as $tests_tok

    | (if $over then (($total / $limit) | ceil) else 1 end) as $nbatches

    | ($active | sort_by(-(.tokens_est // 0)) | .[0:5]
       | map("\(.path) (\(.tokens_est // 0) tokens)") | join(", ")) as $top5

    | {
        total: $total,
        limit: $limit,
        over_budget: $over,
        sections: $sections,
        options: [
          {
            action: "diff-first",
            estimated_reduction: $df_red,
            applicable: $df_app,
            detail: "\($big | length) arquivo(s) integral(is) >=100 linhas somando \($bigsum) tokens; diff estimado em 30% do conteudo integral (proxy conservador), reducao estimada = 70%"
          },
          {
            action: "drop-tests",
            estimated_reduction: $tests_tok,
            applicable: ($tests_tok > 0),
            detail: "remove a secao Testes associados (\($tests_tok) tokens)"
          },
          {
            action: "split-batches",
            estimated_reduction: 0,
            applicable: $over,
            detail: "\($nbatches) lotes estimados (nao reduz o total; divide em packs <= limite)"
          },
          {
            action: "drop-files",
            estimated_reduction: 0,
            applicable: true,
            detail: "reducao depende da escolha; top 5 arquivos por tokens_est: \(if $top5 == "" then "nenhum arquivo ativo" else $top5 end)"
          }
        ]
      }
  ' "$MANIFEST" \
    || { err "falha ao processar o manifest: $MANIFEST"; exit 1; }
}

main "$@"
