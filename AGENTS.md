# Instruções do repositório SpendWise

## Âmbito atual

Este projeto é uma app SwiftUI/SwiftData. Preservar dados existentes e não apagar a base de dados para resolver falhas de migração. Não criar commits ou pushes sem autorização explícita.

## Arquitetura de persistência V2

O diagnóstico, a arquitetura recomendada, as decisões e os conflitos estão em [docs/DATABASE_ARCHITECTURE_V2.md](docs/DATABASE_ARCHITECTURE_V2.md). O plano faseado e os critérios de aceitação estão em [docs/DATABASE_MIGRATION_PLAN.md](docs/DATABASE_MIGRATION_PLAN.md). O estado de execução deve ser mantido em [docs/DATABASE_MIGRATION_PROGRESS.md](docs/DATABASE_MIGRATION_PROGRESS.md).

Antes de alterar modelos ou fluxos financeiros, ler estes três documentos, confirmar a fase autorizada e preservar compatibilidade com backups antigos. A arquitetura deve calcular na alteração e consultar na apresentação; a conta corrente não deve carregar o histórico completo.

## Validação

Usar o build e os testes do Xcode para validar alterações. Não assumir que os testes passaram sem os executar. Registar no progresso os testes, benchmarks, migrações e resultados.

