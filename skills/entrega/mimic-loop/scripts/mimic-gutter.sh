#!/usr/bin/env bash
# mimic-gutter.sh — deteccao de thrashing / estagnacao (git + saga)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SAGA="$SCRIPT_DIR/mimic-saga.sh"

usage() { echo "Usage: mimic-gutter.sh check <workspace> [--commits N] [--thrash-threshold N] [--json]"; }

cmd_check() {
  local ws="" commits=10 thr=3 json=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --commits) commits="${2:-10}"; shift 2 ;;
      --thrash-threshold) thr="${2:-3}"; shift 2 ;;
      --json) json=1; shift ;;
      *) ws="$1"; shift ;;
    esac
  done
  ws="$(cd "${ws:-.}" && pwd)"
  command -v jq >/dev/null 2>&1 || { echo "jq required" >&2; exit 1; }

  local evidence=()
  local same_file_count=0
  if git -C "$ws" rev-parse --git-dir >/dev/null 2>&1; then
    local files
    files="$(git -C "$ws" log -n "$commits" --name-only --pretty=format: 2>/dev/null | sed '/^$/d' | head -30)"
    local top
    top="$(echo "$files" | sort | uniq -c | sort -rn | head -1)"
    same_file_count="$(echo "$top" | awk '{print $1}')"
    [[ -z "$same_file_count" ]] && same_file_count=0
    if [[ "${same_file_count:-0}" -ge "$thr" ]]; then
      evidence+=("same file touched in >=${thr} recent commits")
    fi
  fi

  export MIMIC_WORKSPACE="$ws"
  local signal="OK" reason="no gutter pattern detected" suggestion="continue"
  if [[ "${same_file_count:-0}" -ge "$thr" ]]; then
    signal="GUTTER"
    reason="possible thrashing on same paths"
    suggestion="rotate context or escalate after 3 consecutive GUTTER"
  fi

  if [[ "$json" -eq 1 ]]; then
    local ev_json='[]'
    if [[ ${#evidence[@]} -gt 0 ]]; then
      ev_json="$(printf '%s\n' "${evidence[@]}" | jq -R . | jq -s .)"
    fi
    jq -nc \
      --arg sig "$signal" \
      --arg rea "$reason" \
      --arg sug "$suggestion" \
      --argjson ev "$ev_json" \
      '{signal:$sig, reason:$rea, evidence:$ev, suggestion:$sug}'
  else
    echo "$signal: $reason"
  fi
}

main() {
  [[ $# -ge 1 ]] || { usage; exit 1; }
  case "$1" in
    check) shift; cmd_check "$@" ;;
    *) usage; exit 1 ;;
  esac
}

main "$@"
