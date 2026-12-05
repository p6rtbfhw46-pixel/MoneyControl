# SpendWise — Plano de migração da base de dados V2

Este plano não foi executado. A ordem privilegia compatibilidade, equivalência funcional e reversibilidade.

## Fases

| Fase | Objetivo | Ficheiros/áreas | Dependências |
| --- | --- | --- | --- |
| 0 | Baseline e inventário | `MoneyControlApp.swift`, `Item.swift`, `MoneyDomain.swift`, testes, scripts de medição | Aprovação da arquitetura |
| 1 | Contratos financeiros e dinheiro | novo domínio/DTOs, `MoneyCalculationService.swift`, testes | Decisão `Int64`/`Decimal` |
| 2 | Modelos V2 paralelos | `Item.swift` ou ficheiros de Models dedicados, schema V2 | Fase 1 |
| 3 | Repositories e serviços | novos repositories/services; sem remover views antigas | Fase 2 |
| 4 | Materialização incremental | `RecurrenceGenerationService`, `MoneyControlApp.swift`, lifecycle | Fases 2–3 |
| 5 | Saldos e resumos | `BalanceService`, `MonthlySummaryService`, `PaymentService` | Fase 4 |
| 6 | Migração V1→V2 | `MoneyControlApp.swift`, `DatabaseMigrationService`, backup adapters | Fases 2–5 |
| 7 | Leitura da conta corrente | `ContentView.swift`, `CurrentAccountSummaryViews.swift`, componentes de calendário | Migração validada |
| 8 | Escritas e restantes áreas | `TransactionEditor.swift`, `AccountsViews.swift`, `CreditViews.swift`, `SavingsViews.swift`, `PlanningViews.swift`, `SettingsEditor.swift` | Fase 7 |
| 9 | Reconciliação e recuperação | `DataIntegrityService`, UI de manutenção, logs | Fases 6–8 |
| 10 | Remoção gradual do legado | schema/modelos e queries antigas | Aceitação completa |

## Dependências e riscos

- A maior dependência é preservar a semântica existente de `MoneyTransaction`, especialmente orçamento do mês seguinte, semanas, exclusões e pagamentos parciais.
- `Double` persistido pode introduzir diferenças de arredondamento na comparação V1/V2.
- A ausência de relações SwiftData explícitas exige validação manual de referências e uma estratégia clara para apagar entidades.
- O backup atual substitui o store local; uma importação V2 interrompida precisa de backup automático antes da substituição.
- Ativar CloudKit durante esta refatoração aumentaria o risco por constraints e relações; recomenda-se não o fazer nesta versão.
- Migrações que alterem nomes/tipos diretamente podem tornar o store ilegível; manter schemas versionados e IDs originais.
- Operações em vários contextos podem duplicar pagamentos/saldos; todas as mutações financeiras devem passar por um serviço isolado.

## Testes e critérios de aceitação

Cada fase deve incluir testes unitários Swift Testing, testes de migração com stores reais temporários e UI tests apenas para fluxos observáveis. A equivalência V1/V2 deve comparar por período, conta, categoria, totais projetados/reais, saldo e estado de pagamentos.

Casos obrigatórios: recorrências mensais/anuais e restantes periodicidades; fevereiro/bissexto; mudança de ano; dias inexistentes; rendimento no mês seguinte; pagamentos parciais; retroatividade; transferências; créditos; poupanças; planeamentos; exclusões; duplicados; migração; backup; reconciliação; inatividade prolongada.

Performance: gerar cenários de 1.000, 10.000, 50.000 e 100.000 movimentos. Medir arranque, mudança de mês, conta corrente, filtros, pagamento, análises, memória e bloqueios. A consulta da conta corrente deve depender essencialmente do período selecionado, não do número total de anos.

Critérios: zero perda/duplicação de dados; IDs preservados; migração repetível ou bloqueada com estado explícito; saldo e resumo reconciliáveis; geração idempotente; UI sem regressão funcional; backup antigo importável; testes executados e resultados registados.

## Recuperação de falhas

1. Criar e validar um backup exportado antes da migração.
2. Escrever um marcador de migração com versão, fase e checksum; não marcar concluída antes da validação.
3. Em falha, manter o store legado intacto quando possível e abrir modo de recuperação.
4. Se a fase de cópia for retomável, continuar apenas por IDs não materializados; caso contrário, restaurar o backup para uma cópia temporária e comparar.
5. Nunca apagar o store antigo como “correção” automática.
6. Após sucesso, executar reconciliação e gerar relatório antes de remover qualquer modelo legado.

