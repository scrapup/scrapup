#!/usr/bin/env bash
# mimic-retry.sh — backoff exponencial, jitter, is-retryable
set -euo pipefail

usage() {
  cat <<'EOF'
Usage:
  mimic-retry.sh calc-delay <N> [--base <seconds>] [--max <seconds>] [--jitter]
  mimic-retry.sh calc-delay --attempt <N> [--base <seconds>] [--max <seconds>] [--jitter]
  mimic-retry.sh is-retryable [message]
  mimic-retry.sh exec --retries <N> --base <s> --max <s> -- <command...>
EOF
}

calc_delay() {
  local attempt=1 base=1 max=60 jitter=0 _positional_set=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --attempt) attempt="${2:-1}"; shift 2 ;;
      --base) base="${2:-1}"; shift 2 ;;
      --max) max="${2:-60}"; shift 2 ;;
      --jitter) jitter=1; shift ;;
      *)
        if [[ "$_positional_set" -eq 0 && "$1" =~ ^[0-9]+$ ]]; then
          attempt="$1"; _positional_set=1
        fi
        shift ;;
    esac
  done
  # delay = min(max, base * 2^(attempt-1)) em segundos → ms
  local pow=$((attempt - 1))
  local delay="$base"
  local i
  for ((i=0; i<pow; i++)); do
    delay=$((delay * 2))
    [[ $delay -le $max ]] || { delay=$max; break; }
  done
  if [[ "$jitter" -eq 1 ]]; then
    local r=$((RANDOM % 1000))
    delay=$((delay * 1000 + r))
    echo "$delay"
  else
    echo $((delay * 1000))
  fi
}

is_retryable() {
  local msg="${1:-}"
  if [[ -z "$msg" && ! -t 0 ]]; then msg="$(cat || true)"; fi
  msg="$(echo "$msg" | tr '[:upper:]' '[:lower:]')"
  case "$msg" in
    *429*|*timeout*|*502*|*503*|*504*|*econnreset*|*etimedout*|*rate*limit*|*temporar*) return 0 ;;
    *) return 1 ;;
  esac
}

cmd_exec() {
  local retries=3 base=1 max=60
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --retries) retries="${2:-3}"; shift 2 ;;
      --base) base="${2:-1}"; shift 2 ;;
      --max) max="${2:-60}"; shift 2 ;;
      --) shift; break ;;
      *) shift ;;
    esac
  done
  [[ $# -ge 1 ]] || { echo "exec needs command after --" >&2; exit 1; }
  local attempt=1
  while true; do
    if "$@"; then return 0; fi
    local out
    out="$(calc_delay --attempt "$attempt" --base "$base" --max "$max" --jitter)"
    [[ "$attempt" -ge "$retries" ]] && return 1
    sleep "$(awk "BEGIN {printf \"%f\", $out/1000}")"
    attempt=$((attempt + 1))
  done
}

main() {
  [[ $# -ge 1 ]] || { usage; exit 1; }
  case "$1" in
    calc-delay) shift; calc_delay "$@" ;;
    is-retryable) shift; if is_retryable "${1:-}"; then exit 0; else exit 1; fi ;;
    exec) shift; cmd_exec "$@" ;;
    -h|--help) usage ;;
    *) usage; exit 1 ;;
  esac
}

main "$@"
