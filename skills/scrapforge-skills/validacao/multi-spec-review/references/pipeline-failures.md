# Matriz de falhas do pipeline MSR

Consultar quando um script MSR falhar ou o comportamento do orquestrador for ambíguo.
Detalhe dos contratos CLI: `scripts/msr-*.sh --help` e plan.md secao 4.1.

| Componente | Falha | Estrategia | Impacto |
|---|---|---|---|
| `msr-scope.sh` | Escopo vazio apos filtro | Abortar com mensagem; nao despachar agents | Review nao executa |
| `msr-scope.sh` | Repo sem git / base ref invalida | exit 1 + stderr | Review nao executa |
| `msr-pack.sh` | exit != 0 (git, arquivo ilegivel) | Abortar com stderr no chat; **nunca** fallback para exploracao livre (RN-11) | Review nao executa |
| `msr-pack.sh` | `rg`/`jq` ausentes | Preflight exit 2 + instrucao de instalacao | Review nao executa |
| `msr-di-map.sh` | Token nao resolvido | Status `NAO_ENCONTRADO`/`DINAMICO` no mapa; nao falha o pack | Agent decide finding vs limitacao |
| `msr-budget.sh` | Manifest invalido | exit 1 + stderr | Orquestrador aborta |
| `msr-budget.sh` | Pack > teto | Pausa + questionario (ver `budget-protocol.md`) | Utilizador decide |
| `msr-validate.sh` | JSON invalido | Re-dispatch unico com mesmo pack; depois spec failed | Report parcial sinalizado |
| Agent | > 3 leituras excepcionais | Warning em metrics; avaliacao prossegue | Confianca reduzida no report |
| mcp-saga (leitura) | Indisponivel | Prosseguir sem bloco de contexto (fallback vigente) | Review sem historico |
| mcp-saga (escrita) | Indisponivel | Registrar falha no resumo operacional; nao interromper report | Telemetria perdida |

**Regra RN-11:** qualquer falha na montagem do pack aborta a execucao. Proibido degradar
silenciosamente para o modo antigo (lista de arquivos + exploracao por agent).
