# Instruções do repositório SpendWise

## Âmbito atual

Este projeto é uma app SwiftUI/SwiftData. Preservar dados existentes e não apagar a base de dados para resolver falhas de migração. Não criar commits ou pushes sem autorização explícita.

## Arquitetura de persistência V2

O diagnóstico, a arquitetura recomendada, as decisões e os conflitos estão em [docs/DATABASE_ARCHITECTURE_V2.md](docs/DATABASE_ARCHITECTURE_V2.md). O plano faseado e os critérios de aceitação estão em [docs/DATABASE_MIGRATION_PLAN.md](docs/DATABASE_MIGRATION_PLAN.md). O estado de execução deve ser mantido em [docs/DATABASE_MIGRATION_PROGRESS.md](docs/DATABASE_MIGRATION_PROGRESS.md).

Antes de alterar modelos ou fluxos financeiros, ler estes três documentos, confirmar a fase autorizada e preservar compatibilidade com backups antigos. A arquitetura deve calcular na alteração e consultar na apresentação; a conta corrente não deve carregar o histórico completo.

A V2 será a primeira arquitetura de persistência publicada. Instalações novas devem criar diretamente o schema V2 e não devem incluir modelos, serviços ou migração automática V1→V2. A conversão dos dados do dispositivo pessoal de desenvolvimento é uma operação única, executada sobre uma cópia/backup validado através de uma ferramenta temporária ou target de desenvolvimento isolado. O conversor não deve fazer parte do target de produção após a validação.

Nunca apagar automaticamente a store V1 ou o backup original. Uma conversão só pode ser considerada concluída depois de relatório de contagens, relações, diferenças monetárias, saldos, resumos e equivalência financeira/funcional.

## Validação

Usar o build e os testes do Xcode para validar alterações. Não assumir que os testes passaram sem os executar. Registar no progresso os testes, benchmarks, migrações e resultados.
