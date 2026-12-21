#!/usr/bin/env bash
# run-evals.sh — executa assertions do evals.json (regressao comportamental MSR)
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO_ROOT="$(cd "$ROOT/../../.." && pwd)"
cd "$REPO_ROOT"

PASS=0
FAIL=0

run_assert() {
  local id="$1" cmd="$2" expect_fail="${3:-0}"
  if [[ "$expect_fail" == 1 ]]; then
    if eval "$cmd" >/dev/null 2>&1; then
      echo "FAIL $id (esperava exit != 0)"
      FAIL=$((FAIL + 1))
    else
      echo "ok $id"
      PASS=$((PASS + 1))
    fi
  else
    if eval "$cmd" >/dev/null 2>&1; then
      echo "ok $id"
      PASS=$((PASS + 1))
    else
      echo "FAIL $id"
      FAIL=$((FAIL + 1))
    fi
  fi
}

echo "==> evals: suite MSR + artefactos"
run_assert "eval-scope-filter" \
  "bash skills/validacao/multi-spec-review/scripts/msr-scope.sh --mode validate --repo skills/validacao/multi-spec-review/fixtures/nestjs-mini --files 'src/payment/payment.service.ts,README.md,.env' --json | jq -e '[.excluded[] | select(.reason == \"sensitive\")] | length >= 1'"

run_assert "eval-pack-sections" \
  "SCOPE=\$(mktemp); bash skills/validacao/multi-spec-review/scripts/msr-scope.sh --mode validate --repo skills/validacao/multi-spec-review/fixtures/nestjs-mini --files src/payment/payment.service.ts --json > \"\$SCOPE\"; OUT=\$(mktemp -d); bash skills/validacao/multi-spec-review/scripts/msr-pack.sh --repo skills/validacao/multi-spec-review/fixtures/nestjs-mini --scope \"\$SCOPE\" --mode validate --out \"\$OUT\"; jq -e '.sections | has(\"deps\") and has(\"di_map\")' \"\$OUT\"/pack-*.json"

run_assert "eval-di-statuses" \
  "SCOPE=\$(mktemp); bash skills/validacao/multi-spec-review/scripts/msr-scope.sh --mode validate --repo skills/validacao/multi-spec-review/fixtures/nestjs-mini --files src/payment/payment.service.ts --json > \"\$SCOPE\"; bash skills/validacao/multi-spec-review/scripts/msr-di-map.sh --repo skills/validacao/multi-spec-review/fixtures/nestjs-mini --scope \"\$SCOPE\" --json | jq -e '[.tokens[].status] | (index(\"NAO_ENCONTRADO\") != null)'"

run_assert "eval-validate-valid" \
  "bash skills/validacao/multi-spec-review/scripts/msr-validate.sh --schema agent-return --file skills/validacao/multi-spec-review/fixtures/returns/retorno-valido.json"

run_assert "eval-validate-invalid" \
  "bash skills/validacao/multi-spec-review/scripts/msr-validate.sh --schema agent-return --file skills/validacao/multi-spec-review/fixtures/returns/retorno-invalido-sem-metrics.json" \
  1

run_assert "eval-skill-no-mimic" \
  "! grep -qi mimic-loop skills/validacao/multi-spec-review/SKILL.md"

run_assert "eval-skill-msr-pack" \
  "grep -q msr-pack.sh skills/validacao/multi-spec-review/SKILL.md"

run_assert "eval-agents-read-only" \
  "for f in agents/reviewer-{qa,security,architecture,clean-code,observability,performance,testing,homogeneity,ethics}.md; do grep -q '^tools: Read$' \"\$f\" || exit 1; done"

run_assert "eval-consolidation-quality" \
  "grep -qi 'indicador de qualidade' skills/validacao/multi-spec-review/consolidation-template.md"

run_assert "eval-e2e-pipeline" \
  "bash skills/validacao/multi-spec-review/tests/run-tests.sh --filter e2e"

echo "==> evals: run-tests.sh"
if bash skills/validacao/multi-spec-review/tests/run-tests.sh; then
  echo "ok eval-run-tests"
  PASS=$((PASS + 1))
else
  echo "FAIL eval-run-tests"
  FAIL=$((FAIL + 1))
fi

echo "----------------------------------------"
echo "evals: $PASS ok, $FAIL FAIL"
[[ "$FAIL" -eq 0 ]]
