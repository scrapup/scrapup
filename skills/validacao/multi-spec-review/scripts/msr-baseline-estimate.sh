#!/usr/bin/env bash
# msr-baseline-estimate.sh — estimativa comparativa old (exploracao) vs new (pack single-shot)
# Uso: msr-baseline-estimate.sh --manifest pack.json [--files-count N] [--prompt-old-dir git_ref] [--prompt-new-dir path]
set -euo pipefail

err() { echo "msr-baseline-estimate: $*" >&2; }

MANIFEST=""
FILES_COUNT=""
REPO_ROOT="$(pwd)"
PROMPT_OLD_REF="HEAD"
PROMPT_NEW_DIR="agents"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --manifest) MANIFEST="$2"; shift 2 ;;
    --files-count) FILES_COUNT="$2"; shift 2 ;;
    --repo) REPO_ROOT="$2"; shift 2 ;;
    --prompt-old-ref) PROMPT_OLD_REF="$2"; shift 2 ;;
    --prompt-new-dir) PROMPT_NEW_DIR="$2"; shift 2 ;;
    --json) JSON=1; shift ;;
    -h|--help)
      cat <<'EOF'
Usage: msr-baseline-estimate.sh --manifest pack.json [--files-count N] [--repo path] [--json]

Estima tokens de input total (9 agents) para fluxo antigo (exploracao multi-turno)
vs fluxo novo (pack inline + single-shot). Heuristica conservadora documentada em
docs/specs/otimizacao-tokens-multi-spec-review/validacao-ab.md.
EOF
      exit 0 ;;
    *) err "flag desconhecida: $1"; exit 1 ;;
  esac
done

command -v jq >/dev/null 2>&1 || { err "jq obrigatorio"; exit 2; }
[[ -n "$MANIFEST" && -f "$MANIFEST" ]] || { err "--manifest obrigatorio e legivel"; exit 1; }

PACK_TOKENS=$(jq -r '.total_tokens_est // 0' "$MANIFEST")
if [[ -z "$FILES_COUNT" ]]; then
  FILES_COUNT=$(jq -r '.scope_file_count // (.files | length) // 0' "$MANIFEST" 2>/dev/null || echo 0)
fi
[[ "$FILES_COUNT" =~ ^[0-9]+$ ]] || FILES_COUNT=0

prompt_bytes() {
  local src="$1"
  local total=0 b f
  for f in reviewer-{qa,security,architecture,clean-code,observability,performance,testing,homogeneity,ethics}.md; do
    if [[ -f "${src}/${f}" ]]; then
      b=$(wc -c < "${src}/${f}" | tr -d ' ')
    else
      b=$(git -C "$REPO_ROOT" show "${src}:agents/$f" 2>/dev/null | wc -c | tr -d ' ')
    fi
    total=$((total + b))
  done
  echo "$total"
}

OLD_BYTES=$(prompt_bytes "$PROMPT_OLD_REF")
NEW_BYTES=$(prompt_bytes "${REPO_ROOT}/${PROMPT_NEW_DIR}")
OLD_PROMPT_TOK=$((OLD_BYTES / 4))
NEW_PROMPT_TOK=$((NEW_BYTES / 4))
OLD_AVG_PROMPT=$((OLD_PROMPT_TOK / 9))
NEW_AVG_PROMPT=$((NEW_PROMPT_TOK / 9))

# Turnos de exploracao (skill vigente pre-otimizacao): 4 ate 15 ficheiros; acima mimic-loop ~6 ficheiros/batch × ~2 turnos/batch
if [[ "$FILES_COUNT" -le 15 ]]; then
  TURNS_OLD=4
else
  batches=$(( (FILES_COUNT + 5) / 6 ))
  TURNS_OLD=$(( batches * 2 + 2 ))
fi

# Tokens de leitura de codigo por turno (media conservadora por ficheiro no escopo)
READ_PER_FILE=800
EXPLORE_PER_AGENT=$(( FILES_COUNT * READ_PER_FILE * TURNS_OLD ))

OLD_PER_AGENT=$(( OLD_AVG_PROMPT + EXPLORE_PER_AGENT ))
NEW_PER_AGENT=$(( NEW_AVG_PROMPT + PACK_TOKENS ))

OLD_TOTAL=$(( OLD_PER_AGENT * 9 ))
NEW_TOTAL=$(( NEW_PER_AGENT * 9 ))

if [[ "$OLD_TOTAL" -gt 0 ]]; then
  REDUCTION_PCT=$(LC_NUMERIC=C awk "BEGIN {printf \"%.1f\", (1 - $NEW_TOTAL / $OLD_TOTAL) * 100}")
else
  REDUCTION_PCT="0.0"
fi

if [[ "${JSON:-0}" == 1 ]]; then
  jq -n \
    --argjson pack "$PACK_TOKENS" \
    --argjson files "$FILES_COUNT" \
    --argjson turns_old "$TURNS_OLD" \
    --argjson old_total "$OLD_TOTAL" \
    --argjson new_total "$NEW_TOTAL" \
    --arg reduction "$REDUCTION_PCT" \
    '{
      pack_tokens: $pack,
      files_in_scope: $files,
      turns_old_per_agent: $turns_old,
      old_flow_total_tokens_est: $old_total,
      new_flow_total_tokens_est: $new_total,
      reduction_pct: ($reduction | tonumber),
      meets_sla_70pct: (($reduction | tonumber) >= 70)
    }'
else
  echo "pack_tokens=$PACK_TOKENS files=$FILES_COUNT turns_old=$TURNS_OLD"
  echo "old_total_est=$OLD_TOTAL new_total_est=$NEW_TOTAL reduction_pct=${REDUCTION_PCT}%"
fi
