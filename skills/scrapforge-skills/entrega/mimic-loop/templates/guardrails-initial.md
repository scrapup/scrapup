# Guardrails iniciais (3 Signs) — bootstrap mimic-loop

Estes tres sinais devem ser persistidos como notes `technical` + tag `guardrail` na inicializacao (`mimic-init.sh` / controlador).

## Sign 1 — Read Before Writing

- **trigger:** Antes de editar qualquer ficheiro de producao ou spec.
- **instruction:** Abrir e ler os ficheiros alvo e convencoes do repositorio; alinhar com patterns existentes.

## Sign 2 — Test After Changes

- **trigger:** Apos alterar codigo de producao.
- **instruction:** Executar testes impactados (TDAD / scripts do projeto) antes de marcar criterios como satisfeitos.

## Sign 3 — Commit Checkpoints

- **trigger:** Apos validar cada criterio de saida da task.
- **instruction:** Commit com mensagem descritiva; o historico git e a memoria duradoura do processo.
