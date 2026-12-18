#!/usr/bin/env bash
# test-msr-di-map.sh — casos do msr-di-map.sh (status dos tokens da fixture
# e direcao inversa via consumers)
set -u -o pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/helpers.sh"

DIMAP="$SCRIPTS_DIR/msr-di-map.sh"

REPO="$(setup_fixture_git)" || { echo "FAIL di-setup falha ao preparar fixture git"; finish; }

# --- escopo = payment.service.ts (5 tokens esperados) ---------------------------
jq -n '{files: ["src/payment/payment.service.ts"]}' > "$MSR_TEST_TMPROOT/di-scope.json"
out="$(bash "$DIMAP" --repo "$REPO" --scope "$MSR_TEST_TMPROOT/di-scope.json" --json 2>/dev/null)"
rc=$?
echo "$out" > "$MSR_TEST_TMPROOT/di-out.json"
DI="$MSR_TEST_TMPROOT/di-out.json"

assert_exit di-01 "di-map executa com exit 0" 0 "$rc"
assert_json di-02 "escopo payment.service.ts produz exatamente 5 tokens" "$DI" \
  '.tokens | length == 5'

assert_json di-03 "CACHE_CLIENT OK com useFactory -> RedisCacheClient" "$DI" \
  '[.tokens[] | select(.token == "CACHE_CLIENT")] as $t
   | ($t | length == 1)
     and $t[0].kind == "inject-identifier"
     and $t[0].status == "OK"
     and $t[0].implementation == "RedisCacheClient (useFactory)"
     and ($t[0].defined_at | startswith("src/cache/tokens.ts:"))
     and ($t[0].provided_at | startswith("src/cache/cache.module.ts:"))'

assert_json di-04 "NOTIFICATION_GATEWAY (literal) NAO_ENCONTRADO" "$DI" \
  '[.tokens[] | select(.token == "NOTIFICATION_GATEWAY")] as $t
   | ($t | length == 1)
     and $t[0].kind == "inject-literal"
     and $t[0].status == "NAO_ENCONTRADO"
     and $t[0].provided_at == null'

assert_json di-05 "buildToken(...) classificado DINAMICO" "$DI" \
  '[.tokens[] | select(.kind == "inject-dynamic")] as $t
   | ($t | length == 1)
     and ($t[0].token | startswith("buildToken("))
     and $t[0].status == "DINAMICO"'

assert_json di-06 "PaymentEntity repository OK via TypeOrmModule.forFeature" "$DI" \
  '[.tokens[] | select(.token == "PaymentEntity")] as $t
   | ($t | length == 1)
     and $t[0].kind == "repository"
     and $t[0].status == "OK"
     and $t[0].implementation == "Repository<PaymentEntity>"
     and ($t[0].defined_at | startswith("src/payment/payment.entity.ts:"))
     and ($t[0].provided_at | startswith("src/payment/payment.module.ts:"))'

assert_json di-07 "LoggerService (DI implicita) NAO_ENCONTRADO" "$DI" \
  '[.tokens[] | select(.token == "LoggerService")] as $t
   | ($t | length == 1)
     and $t[0].kind == "implicit-type"
     and $t[0].status == "NAO_ENCONTRADO"
     and ($t[0].defined_at | startswith("src/payment/payment.service.ts:"))'

assert_json di-08 "escopo sem module nao gera consumers" "$DI" '.consumers == []'

# --- direcao inversa: consumers de cache.module.ts ------------------------------
jq -n '{files: ["src/cache/cache.module.ts"]}' > "$MSR_TEST_TMPROOT/di-scope2.json"
out="$(bash "$DIMAP" --repo "$REPO" --scope "$MSR_TEST_TMPROOT/di-scope2.json" --json 2>/dev/null)"
rc=$?
echo "$out" > "$MSR_TEST_TMPROOT/di-out2.json"
DI2="$MSR_TEST_TMPROOT/di-out2.json"

assert_exit di-09 "di-map do cache.module.ts executa com exit 0" 0 "$rc"
assert_json di-10 "consumers de CACHE_CLIENT apontam para payment.service.ts" "$DI2" \
  '[.consumers[] | select(.token == "CACHE_CLIENT")] as $c
   | ($c | length == 1)
     and ($c[0].used_at | startswith("src/payment/payment.service.ts:"))'

finish
