# SpendWise — Progresso da migração V2

Atualizado em 2026-12-05. Estado: Fase 0 concluída com limitações documentadas; não foram alterados modelos SwiftData nem iniciada a Fase 1.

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
- [x] Aprovação do utilizador.
- [x] Fixar representação monetária: `Int64` em unidades mínimas persistidas; `Decimal` para cálculos intermédios, percentagens e juros.
- [x] Fixar CloudKit fora do âmbito da implementação, mantendo preparação arquitetural.
- [x] Fixar identidade estável/determinística de ocorrências e janela atual + 12 meses.
- [x] Fixar centralização financeira, `operationID` e `AccountMovement` obrigatório para efeitos em contas.
- [x] Fixar saldos persistidos para `SpendAccount`, `CreditAccount` e `SavingAccount`.
- [x] Fixar análises anuais baseadas em `MonthlySummary`.
- [x] Corrigir a documentação para 16 modelos SwiftData.
- [x] Executar baseline de testes e benchmarks da V1.
- [x] Criar fixtures de referência em `docs/DATABASE_V1_BASELINE_REFERENCE.md`.
- [x] Registar benchmark de arranque e limitações em `docs/DATABASE_V1_BASELINE_BENCHMARK.md`.
- [ ] Implementar schema V2.
- [ ] Implementar migração V1→V2.
- [ ] Implementar materialização de recorrências.
- [ ] Implementar saldos/resumos persistidos.
- [ ] Migrar leituras e escritas.
- [ ] Executar testes e benchmarks.
- [ ] Remover legado após equivalência funcional.

## Decisões tomadas

- Manter SwiftData e o store local como base da V2.
- Persistir valores monetários como `Int64` em unidades mínimas, sem assumir duas casas decimais; centralizar `Decimal`, conversão e arredondamento.
- Separar configuração (`RecurringTransaction`) de ocorrência (`MonthlyTransaction`).
- Persistir `MonthlyPeriod` e `MonthlySummary`.
- Manter `AccountMovement` como livro de reconciliação e adicionar saldo persistido a `SpendAccount`.
- Centralizar mutações financeiras em serviços.
- Materializar o mês atual e os 12 meses seguintes de forma incremental e idempotente.
- Não ativar CloudKit nesta fase.
- Não remover modelos antigos antes de migração, comparação e recuperação serem validadas.
- CloudKit não faz parte desta implementação; a preparação limita-se a IDs estáveis, versões, tombstones e operações idempotentes.
- `CreditAccount` e `SavingAccount` também terão saldos persistidos e históricos reconciliáveis.
- As análises anuais consultarão resumos mensais persistidos e detalhes apenas por predicates específicos.

## Problemas/conflitos encontrados

- O `SpendWiseMigrationPlan` atual não tem stages; só existe `SpendWiseSchemaV1`.
- A proposta menciona sincronização, mas o container usa `cloudKitDatabase: .none` e o projeto não apresenta uma configuração CloudKit ativa.
- Existem muitas `@Query` amplas e cálculos em memória; apenas o worker de cálculo usa `FetchDescriptor`, ainda de forma global.
- Mutação financeira está espalhada por várias views, sem um único serviço transacional.
- Saldos atuais são derivados de movimentos carregados, não persistidos.
- O formato de dinheiro atual é `Double`; a migração para `Int64` exige definir escala por moeda, arredondamento e relatório de diferenças.
- O deployment target da app é iOS 26.0; targets de testes estão em iOS 26.5.

## Testes realizados nesta fase

- Inspeção estática dos ficheiros do projeto e das ocorrências de modelos, queries, descriptors, contexts e mutações.
- Leitura dos testes existentes de domínio/backup.
- Consulta da documentação Apple de `SchemaMigrationPlan`, `Index`, `ModelContainer`, concorrência SwiftData e compatibilidade CloudKit.
- Scheme `MoneyControl`: 40/40 testes passaram, 0 falharam, 0 skipped, 0 não executados.
- Scheme `MoneyControl Full Tests`: `MoneyControlUITests/testLaunchPerformance()` passou; média de arranque 0,704 s em 5 medições, desvio relativo 1,695%.
- Ambiente do benchmark: iPhone 13 físico, iOS 27.2.1, arm64.
- A tentativa inicial no scheme `MoneyControl` foi recusada porque o teste de performance estava desativado; não foi alterado o test plan. Foi usado o scheme Full Tests já existente, onde o teste está ativo.
- Não foi executada migração, geração de massa persistente nem alteração de modelos.

## Cálculos financeiros atuais documentados

- `MoneyCalculationService.monthSummary(in:)`: soma rendimentos e despesas previstos no mês, respeita alocação orçamental, exclusões e multiplicidade semanal.
- `paidAmount(for:in:occurrenceDay:)`: soma pagamentos por transação/mês, distribui pagamentos semanais por ocorrência e limita o total ao previsto.
- `isPaid`: considera a ocorrência liquidada quando o pago atinge o valor previsto.
- `accountSummary(until:)`: calcula saldo disponível com rendimentos devidos até à data e apenas despesas pagas, incluindo regras de saldo de abertura e rendimentos recorrentes.
- `annualBalancePoints(in:paidOnly:)`: recalcula pontos mensais para análises anuais a partir das coleções de transações/pagamentos/exclusões.
- Regras de calendário: dia inexistente usa o último dia do mês; recorrências semanal/mensal/trimestral/semestral/anual respeitam ativação, fim, desativação e exclusões.
- Regra orçamental: `currentMonth`, `nextMonth` e mês personalizado distinguem o saldo real do mês de orçamento.
- As fórmulas atuais operam sobre `Double` e coleções em memória; esta é uma limitação baseline, não uma decisão V2.

## Trabalho pendente

Fase 0 está concluída. Aguardar autorização antes de iniciar a Fase 1. Permanecem pendentes: harness de datasets controlados 1k/10k/50k/100k, métricas de consulta/memória/MainActor, fixtures de todos os domínios e implementação faseada conforme o plano aprovado.
