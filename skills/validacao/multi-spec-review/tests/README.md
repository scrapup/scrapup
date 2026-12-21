# Testes dos scripts msr-*

Suite automatizada em bash puro (sem bats) para os 6 scripts de `../scripts/`.

## Como rodar

```bash
bash tests/run-tests.sh                  # suite completa (scripts msr-*)
bash tests/run-tests.sh --filter scope   # apenas test-msr-scope.sh
bash evals/run-evals.sh                  # regressao + artefactos SKILL/agents
bash tests/run-tests.sh --filter e2e     # pipeline e2e sem agents (scope→pack→dedup)
```

## Requisitos

bash, jq, rg (ripgrep) e git. Sem rede; fixtures originais nunca sao tocadas
(cada teste trabalha em copia temporaria, limpa pelo runner via trap).

## Estimativa A/B (tokens)

```bash
bash scripts/msr-baseline-estimate.sh --manifest pack.json --files-count N --json
```

Relatorio: `docs/specs/otimizacao-tokens-multi-spec-review/validacao-ab.md`

## Estrutura

- `run-tests.sh` — runner: descobre `test-msr-*.sh`, agrega PASS/FAIL, exit != 0 em falha
- `helpers.sh` — asserts (`assert_eq`, `assert_exit`, `assert_json`, `assert_contains`,
  `assert_not_contains`) e `setup_fixture_git` (copia de `fixtures/nestjs-mini` com git init)
- `test-msr-*.sh` — um ficheiro por script (deps e degrade testados via `msr-pack.sh`)
