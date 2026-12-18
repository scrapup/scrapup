#!/usr/bin/env bash
# mimic-tasks.sh — parse markdown checkboxes, cache JSON, grupos
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

usage() {
  cat <<'EOF'
Usage:
  mimic-tasks.sh parse <file.md> [--json] [--cache]
  mimic-tasks.sh list <workspace> [--json] [--status pending|done|all]
  mimic-tasks.sh next <workspace> [--json]
    Nota: next --json retorna a palavra JSON null (sem quotes) quando nao ha tasks pendentes; exit code 0.
    Consumidores nao devem usar jq -e sobre a saida bruta — null faz jq -e falhar com exit 1.
  mimic-tasks.sh count <workspace>
  mimic-tasks.sh complete <workspace> <task-id>
  mimic-tasks.sh groups <workspace> [--json]
EOF
}

_need_jq() { command -v jq >/dev/null 2>&1 || { echo "jq required" >&2; exit 1; }; }

_json_escape() {
  printf '%s' "$1" | jq -Rs '.'
}

_parse_md() {
  local file="$1"
  _need_jq
  [[ -f "$file" ]] || { echo '[]'; return 0; }
  # Regex em variáveis: padrões com `[[:` dentro de `[[ ... =~ ... ]]` quebram o parser do bash.
  local re_done='^-\ +\[[xX]\][[:space:]]*(.*)$'
  local re_pending='^-\ +\[[[:space:]]\][[:space:]]*(.*)$'
  local re_model='\[[mM][oO][dD][eE][lL]:[[:space:]]*([A-Za-z0-9._-]+)[[:space:]]*\]'
  local grp=0
  local line line_no=0 desc st id j model
  local -a objs=()
  while IFS= read -r line || [[ -n "$line" ]]; do
    line_no=$((line_no + 1))
    if [[ "$line" =~ ^##[[:space:]]+Grupo[[:space:]]+([0-9]+) ]]; then
      grp="${BASH_REMATCH[1]}"
      continue
    fi
    if [[ "$line" =~ ^##[[:space:]]+Sem[[:space:]]+grupo ]]; then
      grp=999
      continue
    fi
    if [[ "$line" =~ $re_done ]]; then
      st="done"
      desc="${BASH_REMATCH[1]}"
    elif [[ "$line" =~ $re_pending ]]; then
      st="pending"
      desc="${BASH_REMATCH[1]}"
    else
      continue
    fi
    id="line_${line_no}"
    # Tag opcional de modelo sugerido: `[model: haiku|sonnet|opus|fable]` (case-insensitive).
    # Ausente ou invalida -> model null (controlador usa o modelo herdado).
    model=""
    if [[ "$desc" =~ $re_model ]]; then
      model="$(printf '%s' "${BASH_REMATCH[1]}" | tr '[:upper:]' '[:lower:]')"
      local tag="${BASH_REMATCH[0]}"
      desc="${desc%%"$tag"*}${desc#*"$tag"}"
      desc="$(printf '%s' "$desc" | sed -E 's/[[:space:]]+$//; s/[[:space:]]{2,}/ /g')"
      case "$model" in
        haiku|sonnet|opus|fable) ;;
        *) echo "[WARN] linha ${line_no}: modelo '${model}' invalido; usando herdado" >&2; model="" ;;
      esac
    fi
    j="$(jq -nc --arg id "$id" --argjson line "$line_no" --arg st "$st" --argjson g "$grp" --arg desc "$desc" \
      --arg model "$model" \
      '{id:$id,line:$line,status:$st,group:$g,description:$desc,model:(if $model == "" then null else $model end)}')"
    objs+=("$j")
  done <"$file"
  if [[ ${#objs[@]} -eq 0 ]]; then
    echo '[]'
  else
    printf '%s\n' "${objs[@]}" | jq -s '.'
  fi
}

cmd_parse() {
  local file="" json=0 cache=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --json) json=1; shift ;;
      --cache) cache=1; shift ;;
      *) file="$1"; shift ;;
    esac
  done
  [[ -n "$file" ]] || { usage; exit 1; }
  local arr
  arr="$(_parse_md "$file")"
  if [[ "$cache" -eq 1 ]]; then
    local root="${MIMIC_WORKSPACE:-$(pwd)}"
    mkdir -p "$root/.mimic"
    printf '%s\n' "$arr" >"$root/.mimic/tasks.cache.json"
  fi
  if [[ "$json" -eq 1 ]]; then
    echo "$arr"
  else
    echo "$arr" | jq -r '.[] | "\(.id) [\(.status)] (g\(.group)) \(.description)"'
  fi
}

_load_tasks_json() {
  local ws="$1"
  local f="$ws/.mimic/tasks.cache.json"
  if [[ -f "$f" ]]; then
    jq -c '.' "$f" 2>/dev/null || echo '[]'
  else
    echo '[]'
  fi
}

cmd_list() {
  local ws="" json=0 status="all"
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --json) json=1; shift ;;
      --status) status="${2:-}"; shift 2 ;;
      *) ws="$1"; shift ;;
    esac
  done
  _need_jq
  ws="$(cd "${ws:-.}" && pwd)"
  local arr filtered
  arr="$(_load_tasks_json "$ws")"
  filtered="$(echo "$arr" | jq --arg st "$status" '
    if $st == "pending" then map(select(.status == "pending"))
    elif $st == "done" then map(select(.status == "done"))
    else . end
  ')"
  if [[ "$json" -eq 1 ]]; then echo "$filtered"
  else echo "$filtered" | jq -r '.[] | "\(.id) [\(.status)] \(.description)"'
  fi
}

cmd_next() {
  local ws="" json=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --json) json=1; shift ;;
      *) ws="$1"; shift ;;
    esac
  done
  _need_jq
  ws="$(cd "${ws:-.}" && pwd)"
  local arr n
  arr="$(_load_tasks_json "$ws")"
  n="$(echo "$arr" | jq '[.[] | select(.status == "pending")] | sort_by(.group, .line) | .[0]')"
  # Sem pending: n e vazio aqui; emitimos "null" (literal) com exit 0 — ver nota em usage().
  if [[ "$json" == 1 ]]; then echo "${n:-null}"
  else echo "$n" | jq -r 'if . == null then "" else "\(.id) \(.description)" end'
  fi
  return 0
}

cmd_count() {
  local ws="${1:-.}"
  _need_jq
  ws="$(cd "$ws" && pwd)"
  local arr d t
  arr="$(_load_tasks_json "$ws")"
  d="$(echo "$arr" | jq '[.[] | select(.status == "done")] | length')"
  t="$(echo "$arr" | jq 'length')"
  echo "$d:$t"
}

cmd_complete() {
  local ws="$1" tid="$2"
  _need_jq
  ws="$(cd "$ws" && pwd)"
  local f="$ws/.mimic/tasks.cache.json"
  [[ -f "$f" ]] || { echo "no cache — run parse --cache first" >&2; exit 1; }
  local new
  new="$(jq --arg id "$tid" 'map(if .id == $id then .status = "done" else . end)' "$f")"
  printf '%s\n' "$new" >"$f"
  echo "ok"
}

cmd_groups() {
  local ws="" json=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --json) json=1; shift ;;
      *) ws="$1"; shift ;;
    esac
  done
  _need_jq
  ws="$(cd "${ws:-.}" && pwd)"
  local arr g
  arr="$(_load_tasks_json "$ws")"
  g="$(echo "$arr" | jq 'group_by(.group) | map({group: .[0].group, pending: ([.[] | select(.status == "pending")] | length)})')"
  if [[ "$json" -eq 1 ]]; then echo "$g"
  else echo "$g" | jq -r '.[] | "group \(.group): \(.pending) pending"'
  fi
}

main() {
  [[ $# -ge 1 ]] || { usage; exit 1; }
  case "$1" in
    parse) shift; cmd_parse "$@" ;;
    list) shift; cmd_list "$@" ;;
    next) shift; cmd_next "$@" ;;
    count) shift; cmd_count "$@" ;;
    complete) shift; cmd_complete "$@" ;;
    groups) shift; cmd_groups "$@" ;;
    -h|--help) usage ;;
    *) usage; exit 1 ;;
  esac
}

main "$@"
