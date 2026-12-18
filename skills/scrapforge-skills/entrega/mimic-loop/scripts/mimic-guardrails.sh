#!/usr/bin/env bash
# mimic-guardrails.sh — listar, formatar, similaridade
# Auto-imports from .mimic/mcp-notes-snapshot.json if local-saga is sparse.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SAGA="$SCRIPT_DIR/mimic-saga.sh"
SYNC="$SCRIPT_DIR/mimic-sync.sh"

_auto_sync_if_needed() {
  local ws="$1" pname="$2"
  local snapshot="$ws/.mimic/mcp-notes-snapshot.json"
  [[ -f "$snapshot" ]] || return 0
  [[ -x "$SYNC" ]] || chmod +x "$SYNC" 2>/dev/null || return 0
  export MIMIC_WORKSPACE="$ws"
  "$SYNC" pull "$ws" --project-name "$pname" <"$snapshot" >/dev/null 2>&1 || true
}

usage() {
  cat <<'EOF'
Usage:
  mimic-guardrails.sh list <workspace> [--json] [--active-only]
  mimic-guardrails.sh similar <workspace> [--json] [--min-group 3]
  mimic-guardrails.sh format <workspace>
EOF
}

cmd_list() {
  local ws="" json=0 active=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --json) json=1; shift ;;
      --active-only) active=1; shift ;;
      *) ws="$1"; shift ;;
    esac
  done
  ws="$(cd "${ws:-.}" && pwd)"
  export MIMIC_WORKSPACE="$ws"
  command -v jq >/dev/null 2>&1 || exit 1
  # Lê projecto default do ficheiro marker se existir
  local pname="exec:mimic:default"
  [[ -f "$ws/.mimic/project.name" ]] && pname="$(cat "$ws/.mimic/project.name")"
  _auto_sync_if_needed "$ws" "$pname"
  local raw
  raw="$("$SAGA" note-list --project "$pname" --type technical --tag guardrail --json 2>/dev/null || echo '[]')"
  local out
  if [[ "$active" -eq 1 ]]; then
    out="$(echo "$raw" | jq '
      map(.c = (.content | if type == "string" then (try fromjson catch {}) else . end))
      | map(select(.c | type == "object" and .sign != null))
      | map(select(.c.retired != true))
      | map({sign: .c.sign, trigger: .c.trigger, instruction: .c.instruction, added_after: .c.added_after})
    ')"
  else
    out="$(echo "$raw" | jq '
      map(.c = (.content | if type == "string" then (try fromjson catch {}) else . end))
      | map(select(.c | type == "object" and .sign != null))
      | map({sign: .c.sign, trigger: .c.trigger, instruction: .c.instruction, added_after: .c.added_after})
    ')"
  fi
  if [[ "$json" -eq 1 ]]; then echo "$out"
  else echo "$out" | jq -r '.[] | "- \(.sign): \(.trigger)"'
  fi
}

cmd_similar() {
  local ws="" json=0 min_g=3
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --json) json=1; shift ;;
      --min-group) min_g="${2:-3}"; shift 2 ;;
      *) ws="$1"; shift ;;
    esac
  done
  ws="$(cd "${ws:-.}" && pwd)"
  export MIMIC_WORKSPACE="$ws"
  local pname="exec:mimic:default"
  [[ -f "$ws/.mimic/project.name" ]] && pname="$(cat "$ws/.mimic/project.name")"
  local raw
  raw="$("$SAGA" note-list --project "$pname" --type technical --tag guardrail --json 2>/dev/null || echo '[]')"
  local sim
  sim="$(echo "$raw" | jq --argjson m "$min_g" '
    [ .[] | .c = (.content | if type == "string" then (try fromjson catch {}) else . end)
      | select(.c.sign != null) | {id: .id, trigger: (.c.trigger // ""), sign: .c.sign} ]
    | group_by(.sign)
    | map(select(length >= $m) | {group: .[0].sign, count: length, triggers: (map(.trigger) | unique), suggested_merge: true})
  ')"
  if [[ "$json" -eq 1 ]]; then echo "$sim"
  else echo "$sim" | jq .
  fi
}

cmd_format() {
  local ws="${1:-.}"
  ws="$(cd "$ws" && pwd)"
  export MIMIC_WORKSPACE="$ws"
  cmd_list "$ws" | sed 's/^/## /'
}

main() {
  [[ $# -ge 1 ]] || { usage; exit 1; }
  case "$1" in
    list) shift; cmd_list "$@" ;;
    similar) shift; cmd_similar "$@" ;;
    format) shift; cmd_format "$@" ;;
    *) usage; exit 1 ;;
  esac
}

main "$@"
