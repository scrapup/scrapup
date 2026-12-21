#!/usr/bin/env bash
# mimic-validate.sh — validacao pragmatica de JSON (campos obrigatorios)
set -euo pipefail

usage() {
  cat <<'EOF'
Usage:
  mimic-validate.sh validate-note <tipo>   # JSON no stdin
  mimic-validate.sh validate-output <tipo>
  mimic-validate.sh validate-context [ficheiro.json]  # JSON via ficheiro ou stdin
  mimic-validate.sh schemas                # lista tipos suportados
EOF
}

_need_jq() { command -v jq >/dev/null 2>&1 || { echo "jq required" >&2; exit 1; }; }

_missing_fields() {
  local doc="$1"
  shift
  local miss=()
  for f in "$@"; do
    echo "$doc" | jq -e --arg f "$f" 'has($f)' >/dev/null 2>&1 || miss+=("$f")
  done
  if [[ ${#miss[@]} -gt 0 ]]; then
    printf '%s\n' "${miss[@]}" | jq -R . | jq -s '{missing: .}'
    return 1
  fi
  return 0
}

validate_note() {
  local kind="$1"
  local doc
  doc="$(cat)"
  _need_jq
  echo "$doc" | jq . >/dev/null 2>&1 || { echo '{"missing":["<invalid json>"]}'; exit 1; }
  case "$kind" in
    guardrail) _missing_fields "$doc" sign trigger instruction added_after || exit 1 ;;
    metrics) _missing_fields "$doc" iteration duration_seconds result tasks_remaining || exit 1 ;;
    metrics_summary) _missing_fields "$doc" summary_range total_iterations total_duration_seconds avg_duration_seconds signals tasks_completed tasks_remaining || exit 1 ;;
    signal) _missing_fields "$doc" type evidence iteration || exit 1 ;;
    context) _missing_fields "$doc" summary next_action || exit 1 ;;
    blocker) _missing_fields "$doc" description evidence attempts || exit 1 ;;
    progress) _missing_fields "$doc" iteration summary || exit 1 ;;
    *) echo "{\"missing\":[\"unknown type: $kind\"]}"; exit 1 ;;
  esac
}

validate_context() {
  local doc
  if [[ -n "${1:-}" ]]; then
    if [[ -f "$1" ]]; then
      doc="$(cat "$1")"
    else
      echo "mimic-validate: ficheiro nao encontrado: $1" >&2
      exit 1
    fi
  else
    doc="$(cat)"
  fi
  _need_jq
  echo "$doc" | jq . >/dev/null 2>&1 || { echo '{"missing":["<invalid json>"]}'; exit 1; }
  _missing_fields "$doc" iteration project tasks_remaining guardrails last_signal blockers || exit 1
}

validate_output() {
  local kind="$1"
  local doc
  doc="$(cat)"
  case "$kind" in
    gutter) _missing_fields "$doc" signal reason evidence suggestion || exit 1 ;;
    tasks_list) echo "$doc" | jq -e 'type == "array"' >/dev/null 2>&1 || { echo '{"missing":["array root"]}'; exit 1; } ;;
    *) echo "{\"missing\":[\"unknown output kind: $kind\"]}"; exit 1 ;;
  esac
}

main() {
  [[ $# -ge 1 ]] || { usage; exit 1; }
  case "$1" in
    validate-note) shift; validate_note "$1" ;;
    validate-output) shift; validate_output "$1" ;;
    validate-context) shift; validate_context "$@" ;;
    schemas) echo "guardrail metrics metrics_summary signal context blocker progress gutter tasks_list" ;;
    -h|--help) usage ;;
    *) usage; exit 1 ;;
  esac
}

main "$@"
