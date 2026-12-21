#!/usr/bin/env bash
# mimic-metrics.sh — sumarizar, tendencia, ultima metrica
# Reads metrics notes from local-saga. If local-saga has no metrics, checks for a
# sync snapshot at .mimic/mcp-notes-snapshot.json (written by controller after the MCP
# note_list) and auto-imports via mimic-sync.sh before reading.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SAGA="$SCRIPT_DIR/mimic-saga.sh"
SYNC="$SCRIPT_DIR/mimic-sync.sh"

usage() {
  cat <<'EOF'
Usage:
  mimic-metrics.sh summarize <workspace> [--range <start-end>] [--json]
  mimic-metrics.sh trend <workspace> [--last N] [--json]
  mimic-metrics.sh last <workspace> [--json]

Notes are read from local-saga. If empty, auto-imports from .mimic/mcp-notes-snapshot.json
(written by the controller after the MCP note_list).
EOF
}

_project_name() {
  local ws="$1"
  local pname="exec:mimic:default"
  [[ -f "$ws/.mimic/project.name" ]] && pname="$(cat "$ws/.mimic/project.name")"
  printf '%s' "$pname"
}

_auto_sync_if_needed() {
  local ws="$1"
  local snapshot="$ws/.mimic/mcp-notes-snapshot.json"
  [[ -f "$snapshot" ]] || return 0
  [[ -x "$SYNC" ]] || chmod +x "$SYNC" 2>/dev/null || return 0
  export MIMIC_WORKSPACE="$ws"
  "$SYNC" pull "$ws" <"$snapshot" >/dev/null 2>&1 || true
}

_metrics_notes() {
  local ws="$1"
  export MIMIC_WORKSPACE="$ws"
  local pname
  pname="$(_project_name "$ws")"
  local pid
  pid="$("$SAGA" project-find --name "$pname" 2>/dev/null || true)"
  [[ -n "$pid" ]] || { echo '[]'; return 0; }
  local raw
  raw="$("$SAGA" note-list --project "$pname" --json 2>/dev/null || echo '[]')"
  local result
  result="$(echo "$raw" | jq '
    map(select(.tag == "metrics"))
    | map(.c = (.content | if type == "string" then (try fromjson catch {}) else . end))
    | map(select(.c.iteration != null))
  ' 2>/dev/null || echo '[]')"

  if [[ "$(echo "$result" | jq 'length')" == "0" ]]; then
    _auto_sync_if_needed "$ws"
    pid="$("$SAGA" project-find --name "$pname" 2>/dev/null || true)"
    [[ -n "$pid" ]] || { echo '[]'; return 0; }
    raw="$("$SAGA" note-list --project "$pname" --json 2>/dev/null || echo '[]')"
    result="$(echo "$raw" | jq '
      map(select(.tag == "metrics"))
      | map(.c = (.content | if type == "string" then (try fromjson catch {}) else . end))
      | map(select(.c.iteration != null))
    ' 2>/dev/null || echo '[]')"
  fi
  echo "$result"
}

cmd_summarize() {
  local ws="" range="all" json=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --range) range="${2:-}"; shift 2 ;;
      --json) json=1; shift ;;
      *) ws="$1"; shift ;;
    esac
  done
  ws="$(cd "${ws:-.}" && pwd)"
  local arr
  arr="$(_metrics_notes "$ws")"
  local summary
  summary="$(echo "$arr" | jq --arg range "$range" '
    map(.c) | sort_by(.iteration) as $m
    | {
        summary_range: $range,
        total_iterations: ($m | length),
        total_duration_seconds: ($m | map(.duration_seconds // 0) | add),
        avg_duration_seconds: (if ($m | length) > 0 then (($m | map(.duration_seconds // 0) | add) / ($m | length)) else 0 end),
        signals: ($m | map(.result // "ROTATE") | reduce .[] as $s ({}; .[$s] += 1)),
        tasks_completed: ($m | map(.tasks_completed // [] | length) | add),
        tasks_remaining: ($m | last | .tasks_remaining // 0),
        trend: "see trend subcommand"
      }
  ')"
  if [[ "$json" -eq 1 ]]; then echo "$summary"
  else echo "$summary" | jq .
  fi
}

cmd_trend() {
  local ws="" lastn=5 json=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --last) lastn="${2:-5}"; shift 2 ;;
      --json) json=1; shift ;;
      *) ws="$1"; shift ;;
    esac
  done
  ws="$(cd "${ws:-.}" && pwd)"
  local arr
  arr="$(_metrics_notes "$ws")"
  local out
  out="$(echo "$arr" | jq --argjson n "$lastn" '
    map(.c) | sort_by(.iteration) | .[- ($n):] as $w
    | if ($w | map(.duration_seconds // 0) | add) <= 0 then {direction:"stable", detail:"insufficient data"}
      elif ($w[-1].duration_seconds // 0) < ($w[0].duration_seconds // 0) then {direction:"improving", detail:"duration decreasing"}
      elif ($w[-1].duration_seconds // 0) > ($w[0].duration_seconds // 0) then {direction:"degrading", detail:"duration increasing"}
      else {direction:"stable", detail:"flat"}
      end
  ')"
  if [[ "$json" -eq 1 ]]; then echo "$out"
  else echo "$out" | jq .
  fi
}

cmd_last() {
  local ws="" json=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --json) json=1; shift ;;
      *) ws="$1"; shift ;;
    esac
  done
  ws="$(cd "${ws:-.}" && pwd)"
  local arr last
  arr="$(_metrics_notes "$ws")"
  last="$(echo "$arr" | jq 'map(.c) | sort_by(.iteration) | last')"
  if [[ "$json" -eq 1 ]]; then echo "${last:-null}"
  else echo "$last" | jq .
  fi
}

main() {
  [[ $# -ge 1 ]] || { usage; exit 1; }
  case "$1" in
    summarize) shift; cmd_summarize "$@" ;;
    trend) shift; cmd_trend "$@" ;;
    last) shift; cmd_last "$@" ;;
    *) usage; exit 1 ;;
  esac
}

main "$@"
