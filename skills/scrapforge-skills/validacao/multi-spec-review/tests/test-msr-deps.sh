#!/usr/bin/env bash
# test-msr-deps.sh — expansao de dependencias 1-hop via msr-pack.sh
# (resolucao relativa, alias, externo, dinamico, assinaturas sem corpo, sem 2-hop)
set -u -o pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/helpers.sh"

PACK="$SCRIPTS_DIR/msr-pack.sh"

REPO="$(setup_fixture_git)" || { echo "FAIL deps-setup falha ao preparar fixture git"; finish; }

# --- pack 1: escopo = payment.service.ts ---------------------------------------
jq -n '{files: ["src/payment/payment.service.ts"], excluded: []}' \
  > "$MSR_TEST_TMPROOT/deps-scope1.json"
res="$(bash "$PACK" --repo "$REPO" --scope "$MSR_TEST_TMPROOT/deps-scope1.json" \
        --mode validate --out "$MSR_TEST_TMPROOT/deps-out1" 2>&1)"
rc=$?
assert_exit deps-01 "pack do escopo payment.service.ts executa com exit 0" 0 "$rc"
MD="$(printf '%s' "$res" | jq -r '.pack_md' 2>/dev/null)"
[[ -f "$MD" ]] || { _fail deps-02 "pack_md existe" "saida: $res"; finish; }

extract_section "$MD" "Dependencias 1-hop" "Testes associados" \
  > "$MSR_TEST_TMPROOT/deps-sec1.md"
DEPS="$MSR_TEST_TMPROOT/deps-sec1.md"
extract_section "$MD" "Nao expandido" "FIM" > "$MSR_TEST_TMPROOT/deps-nonexp1.md"
NONEXP="$MSR_TEST_TMPROOT/deps-nonexp1.md"

assert_contains deps-02 "import relativo expandido (payment.entity)" "$DEPS" \
  "### src/payment/payment.entity.ts"
assert_contains deps-03 "alias @shared expandido (payment.dto)" "$DEPS" \
  "### src/shared/payment.dto.ts"
assert_contains deps-04 "alias @cache expandido (tokens e redis-cache.client)" "$DEPS" \
  "### src/cache/tokens.ts"
assert_contains deps-05 "alias @cache expandido (redis-cache.client)" "$DEPS" \
  "### src/cache/redis-cache.client.ts"
assert_contains deps-06 "import externo vai para Nao expandido com motivo externo" "$NONEXP" \
  '| `src/payment/payment.service.ts` | `@nestjs/common` | externo |'
assert_contains deps-07 "import dinamico resolvivel e expandido (lazy-helper)" "$DEPS" \
  "### src/payment/lazy-helper.ts"
assert_not_contains deps-08 "import dinamico resolvivel nao fica como nao-expandido" "$NONEXP" \
  '`./lazy-helper`'

# interface completa, sem corpos de metodo
assert_contains deps-09 "interface PaymentDto expandida completa (campos presentes)" "$DEPS" \
  "export interface PaymentDto {"
assert_contains deps-10 "interface PaymentDto inclui todos os campos" "$DEPS" \
  "customerId: string;"
assert_contains deps-11 "type exportado presente na expansao" "$DEPS" \
  "export type PaymentStatus = 'pending' | 'approved' | 'rejected' | 'refunded';"
assert_not_contains deps-12 "nenhum corpo de metodo vaza (return null de redis-cache)" "$DEPS" \
  "return null"
assert_not_contains deps-13 "nenhum corpo de funcao vaza (code.trim de lazy-helper)" "$DEPS" \
  "code.trim()"
assert_contains deps-14 "assinatura de metodo presente sem corpo" "$DEPS" \
  "async get<T>(key: string): Promise<T | null>"

# --- pack 2: escopo = payment.module.ts (verifica ausencia de 2-hop) -------------
jq -n '{files: ["src/payment/payment.module.ts"], excluded: []}' \
  > "$MSR_TEST_TMPROOT/deps-scope2.json"
res="$(bash "$PACK" --repo "$REPO" --scope "$MSR_TEST_TMPROOT/deps-scope2.json" \
        --mode validate --out "$MSR_TEST_TMPROOT/deps-out2" 2>&1)"
rc=$?
assert_exit deps-15 "pack do escopo payment.module.ts executa com exit 0" 0 "$rc"
MD2="$(printf '%s' "$res" | jq -r '.pack_md' 2>/dev/null)"
extract_section "$MD2" "Dependencias 1-hop" "Testes associados" \
  > "$MSR_TEST_TMPROOT/deps-sec2.md"
DEPS2="$MSR_TEST_TMPROOT/deps-sec2.md"

assert_contains deps-16 "1-hop do module expandido (cache.module)" "$DEPS2" \
  "### src/cache/cache.module.ts"
assert_not_contains deps-17 "sem 2-hop: tokens.ts (import do cache.module) nao expandido" "$DEPS2" \
  "### src/cache/tokens.ts"
assert_not_contains deps-18 "sem 2-hop: redis-cache.client (import do cache.module) nao expandido" "$DEPS2" \
  "### src/cache/redis-cache.client.ts"
assert_not_contains deps-19 "sem 2-hop: payment.dto (import do payment.service) nao expandido" "$DEPS2" \
  "### src/shared/payment.dto.ts"

finish
