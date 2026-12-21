#!/usr/bin/env bash
# test-msr-baseline-estimate.sh — estimativa A/B reproducivel
set -euo pipefail

# shellcheck source=helpers.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/helpers.sh"

REPO_F="$FIXTURES_DIR/nestjs-mini"

SCOPE=$(mktemp "$MSR_TEST_TMPROOT/scope.XXXXXX")
bash "$SCRIPTS_DIR/msr-scope.sh" --mode validate --repo "$REPO_F" \
  --files "src/payment/payment.service.ts,src/payment/payment.module.ts,src/payment/payment.entity.ts,src/shared/payment.dto.ts,src/cache/tokens.ts" \
  --json > "$SCOPE"
OUT=$(mktemp -d "$MSR_TEST_TMPROOT/pack.XXXXXX")
bash "$SCRIPTS_DIR/msr-pack.sh" --repo "$REPO_F" --scope "$SCOPE" --mode validate --out "$OUT" >/dev/null
MAN=$(ls "$OUT"/pack-*.json | head -1)
EST=$(mktemp "$MSR_TEST_TMPROOT/est.XXXXXX.json")
bash "$SCRIPTS_DIR/msr-baseline-estimate.sh" --manifest "$MAN" --files-count 5 --json > "$EST"

assert_json base-01 "meets_sla_70pct true para escopo pequeno" "$EST" '.meets_sla_70pct == true'
assert_json base-02 "reduction_pct >= 70" "$EST" '.reduction_pct >= 70'
assert_json base-03 "old_flow_total > new_flow_total" "$EST" '.old_flow_total_tokens_est > .new_flow_total_tokens_est'

finish
