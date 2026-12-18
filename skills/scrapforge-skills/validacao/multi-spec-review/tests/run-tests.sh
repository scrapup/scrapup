#!/usr/bin/env bash
# run-tests.sh — runner da suite de testes dos scripts msr-* (bash puro, sem bats)
# Requisitos: bash, jq, rg, git. Descobre e executa tests/test-msr-*.sh,
# agrega PASS/FAIL por caso e total. Exit 0 so se tudo passa.
# Uso: run-tests.sh [--filter <padrao>]
set -u -o pipefail

TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FILTER=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --filter) FILTER="${2:-}"; shift 2 ;;
    -h|--help)
      echo "Uso: run-tests.sh [--filter <padrao>]"
      echo "  --filter <padrao>  executa apenas os test files cujo nome contem o padrao"
      exit 0
      ;;
    *) echo "run-tests: flag desconhecida: $1" >&2; exit 1 ;;
  esac
done

for dep in jq rg git; do
  command -v "$dep" >/dev/null 2>&1 || { echo "run-tests: dependencia ausente: $dep" >&2; exit 1; }
done

# Determinismo: epoch fixo para os nomes de pack
export MSR_TS=1750000000

# Raiz temporaria compartilhada por todos os test files, com cleanup garantido
MSR_TEST_TMPROOT="$(mktemp -d)" || { echo "run-tests: falha ao criar tmpdir" >&2; exit 1; }
export MSR_TEST_TMPROOT
trap 'rm -rf "$MSR_TEST_TMPROOT"' EXIT

TOTAL_OK=0
TOTAL_FAIL=0
FILES_RUN=0
FAILED_CASES=""
SUMMARY=""

for t in "$TESTS_DIR"/test-msr-*.sh; do
  [[ -e "$t" ]] || continue
  name="$(basename "$t")"
  if [[ -n "$FILTER" && "$name" != *"$FILTER"* ]]; then
    continue
  fi
  FILES_RUN=$((FILES_RUN + 1))
  echo "==> $name"
  out="$(bash "$t" 2>&1)"
  rc=$?
  printf '%s\n' "$out"

  ok_n="$(printf '%s\n' "$out" | grep -c '^ok ' || true)"
  fail_n="$(printf '%s\n' "$out" | grep -c '^FAIL ' || true)"

  # test file abortou sem reportar casos: conta como falha do ficheiro
  if [[ $rc -ne 0 && "$fail_n" -eq 0 ]]; then
    fail_n=$((fail_n + 1))
    FAILED_CASES+="$name: (abortou com exit $rc sem reportar casos)"$'\n'
  fi

  while IFS= read -r line; do
    [[ -n "$line" ]] || continue
    FAILED_CASES+="$name: ${line#FAIL }"$'\n'
  done < <(printf '%s\n' "$out" | grep '^FAIL ' || true)

  TOTAL_OK=$((TOTAL_OK + ok_n))
  TOTAL_FAIL=$((TOTAL_FAIL + fail_n))
  SUMMARY+="$(printf '%-32s %3d ok, %3d FAIL' "$name" "$ok_n" "$fail_n")"$'\n'
  echo
done

if [[ $FILES_RUN -eq 0 ]]; then
  echo "run-tests: nenhum test file encontrado (filtro: ${FILTER:-nenhum})" >&2
  exit 1
fi

echo "================ resumo ================"
printf '%s' "$SUMMARY"
echo "----------------------------------------"
echo "total: $TOTAL_OK ok, $TOTAL_FAIL FAIL ($FILES_RUN test files)"

if [[ $TOTAL_FAIL -gt 0 ]]; then
  echo
  echo "casos falhos:"
  printf '%s' "$FAILED_CASES" | sed 's/^/  - /'
  exit 1
fi
exit 0
