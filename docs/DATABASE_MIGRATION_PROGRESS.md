# SpendWise — Progresso da migração V2

Atualizado em 2026-12-05. Estado: análise documental concluída; aguardando aprovação para alterações de código.

## Checklist

- [x] Inventariar modelos SwiftData e schema atual.
- [x] Inventariar `@Query`, `FetchDescriptor` e `ModelContext`.
- [x] Identificar pontos distribuídos de criação, atualização, eliminação e `save()`.
- [x] Analisar recorrências, exclusões, pagamentos parciais e orçamento do mês seguinte.
- [x] Analisar créditos, poupanças, planeamentos, contas, transferências e auditoria.
- [x] Analisar backup/importação/exportação e confirmar ausência de CloudKit ativo.
- [x] Confirmar deployment targets e APIs condicionais observadas.
- [x] Consultar documentação Apple atual de SwiftData sobre migração, índices, concorrência e CloudKit.
- [x] Criar arquitetura recomendada.
- [x] Criar plano faseado e estratégia de recuperação.
- [x] Criar testes/medições propostas.
- [ ] Aprovação do utilizador.
- [ ] Escolher representação monetária.
- [ ] Implementar schema V2.
- [ ] Implementar migração V1→V2.
- [ ] Implementar materialização de recorrências.
- [ ] Implementar saldos/resumos persistidos.
- [ ] Migrar leituras e escritas.
- [ ] Executar testes e benchmarks.
- [ ] Remover legado após equivalência funcional.

## Decisões tomadas

- Manter SwiftData e o store local como base da V2.
- Separar configuração (`RecurringTransaction`) de ocorrência (`MonthlyTransaction`).
- Persistir `MonthlyPeriod` e `MonthlySummary`.
- Manter `AccountMovement` como livro de reconciliação e adicionar saldo persistido a `SpendAccount`.
- Centralizar mutações financeiras em serviços.
- Materializar o mês atual e os 12 meses seguintes de forma incremental e idempotente.
- Não ativar CloudKit nesta fase.
- Não remover modelos antigos antes de migração, comparação e recuperação serem validadas.

## Problemas/conflitos encontrados

- O `SpendWiseMigrationPlan` atual não tem stages; só existe `SpendWiseSchemaV1`.
- A proposta menciona sincronização, mas o container usa `cloudKitDatabase: .none` e o projeto não apresenta uma configuração CloudKit ativa.
- Existem muitas `@Query` amplas e cálculos em memória; apenas o worker de cálculo usa `FetchDescriptor`, ainda de forma global.
- Mutação financeira está espalhada por várias views, sem um único serviço transacional.
- Saldos atuais são derivados de movimentos carregados, não persistidos.
- O formato de dinheiro é `Double`; a V2 precisa de uma decisão para evitar diferenças de arredondamento.
- O deployment target da app é iOS 26.0; targets de testes estão em iOS 26.5.

## Testes realizados nesta fase

- Inspeção estática dos ficheiros do projeto e das ocorrências de modelos, queries, descriptors, contexts e mutações.
- Leitura dos testes existentes de domínio/backup.
- Consulta da documentação Apple de `SchemaMigrationPlan`, `Index`, `ModelContainer`, concorrência SwiftData e compatibilidade CloudKit.
- Não foi executado build, teste automatizado, benchmark ou migração, porque esta tarefa foi explicitamente limitada à análise/documentação.

## Trabalho pendente

Implementar as fases do plano aprovado, acrescentar testes de regressão V1/V2, medir os cenários de escala e atualizar este documento após cada fase com evidência dos comandos/testes executados.

