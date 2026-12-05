# SpendWise — Plano de migração da base de dados V2

Este plano está aprovado. A V2 será a primeira arquitetura publicada; a migração V1→V2 existe apenas para converter uma cópia dos dados do dispositivo pessoal de desenvolvimento. A Fase 1 em preview isolado está autorizada; alterações ao container ativo e às views de produção continuam dependentes da respetiva autorização. A ordem privilegia compatibilidade, equivalência funcional, reversibilidade e uma produção sem dependências V1.

## Fases

| Fase | Objetivo | Ficheiros/áreas | Dependências |
| --- | --- | --- | --- |
| 0 | Baseline e inventário | `MoneyControlApp.swift`, `Item.swift`, `MoneyDomain.swift`, testes, scripts de medição, dados de referência | Aprovação da arquitetura; autorizada |
| 1 | Contratos financeiros e dinheiro | novo domínio/DTOs, `MoneyCalculationService.swift`, testes | Decisão `Int64`/`Decimal` |
| 2 | Modelos V2 paralelos | `Item.swift` ou ficheiros de Models dedicados, schema V2 | Fase 1 |
| 3 | Repositories e serviços | novos repositories/services; sem remover views antigas | Fase 2 |
| 4 | Materialização incremental | `RecurrenceGenerationService`, `MoneyControlApp.swift`, lifecycle | Fases 2–3 |
| 5 | Saldos e resumos | `BalanceService`, `MonthlySummaryService`, `PaymentService` | Fase 4 |
| 6 | Conversão única do backup de desenvolvimento | ferramenta/target temporário, `DatabaseV2MigrationDrafts.swift`, backup adapters, relatório | Fases 2–5 |
| 7 | Leitura da conta corrente | `ContentView.swift`, `CurrentAccountSummaryViews.swift`, componentes de calendário | Migração validada |
| 8 | Escritas e restantes áreas | `TransactionEditor.swift`, `AccountsViews.swift`, `CreditViews.swift`, `SavingsViews.swift`, `PlanningViews.swift`, `SettingsEditor.swift` | Fase 7 |
| 9 | Reconciliação e recuperação | `DataIntegrityService`, UI de manutenção, logs | Fases 6–8 |
| 10 | Limpeza pré-publicação e remoção do legado | target de produção, schema/modelos, queries e serviços antigos | Fases 7–9 e critérios A–F |

### Estratégia específica para o dispositivo de desenvolvimento

A Fase 6 não é uma migração automática do store e não deve ser executada no arranque da app. Será composta por uma ferramenta ou target temporário que:

1. Exporta e valida um backup V1 completo, preservando o ficheiro original e o dispositivo sem alterações.
2. Inventaria também AppStorage, UserDefaults, Keychain e ficheiros auxiliares relevantes, porque o backup JSON atual não prova que esses dados estejam incluídos.
3. Converte cada domínio para DTOs/drafts V2, reutilizando `DatabaseV2MigrationDrafts.swift`, preservando UUIDs, relações, exclusões, pagamentos, períodos orçamentais e valores monetários.
4. Materializa ocorrências históricas necessárias e a janela do mês atual mais 12 meses, sem criar pagamentos, recebimentos ou movimentos reais.
5. Gera um backup V2 versionado e um relatório com contagens, checksums, relações, diferenças de arredondamento, saldos e totais mensais.
6. Importa o backup V2 através do mecanismo normal numa instalação V2 limpa e executa reconciliação.
7. Bloqueia a conclusão se existir qualquer perda, duplicação, referência órfã, diferença financeira não explicada ou configuração omitida sem decisão explícita.

O backup V1 original permanece recuperável durante todo o processo. Uma falha não pode apagar a store original nem substituir silenciosamente uma importação parcial. Depois da validação, o conversor fica arquivado fora do target de produção.

### Fase 10 — limpeza antes da primeira publicação

Depois de A–F estarem aprovados, remover do build de produção os modelos V1, stages V1→V2, serviços de cálculo substituídos, queries globais antigas, adaptadores exclusivos do conversor e verificações de migração do ambiente de desenvolvimento. Manter apenas o schema V2, backups/importação versionados, reconciliação, recuperação e infraestrutura necessária para futuras migrações entre versões públicas. Confirmar por inspeção do grafo de compilação e por um build limpo que uma instalação nova não instancia entidades V1 nem executa conversão no arranque.

## Dependências e riscos

- A maior dependência é preservar a semântica existente de `MoneyTransaction`, especialmente orçamento do mês seguinte, semanas, exclusões e pagamentos parciais.
- `Double` persistido exige migração consistente para `Int64` em unidades mínimas; percentagens/juros usam `Decimal` e uma política única de arredondamento.
- A ausência de relações SwiftData explícitas exige validação manual de referências e uma estratégia clara para apagar entidades.
- O backup atual substitui o store local; uma importação V2 interrompida precisa de backup automático antes da substituição.
- CloudKit está fora desta implementação; IDs, tombstones, versões e operações idempotentes devem apenas preparar uma futura sincronização.
- Migrações que alterem nomes/tipos diretamente podem tornar o store ilegível; manter schemas versionados e IDs originais.
- Operações em vários contextos podem duplicar pagamentos/saldos; todas as mutações financeiras devem passar por um serviço isolado com `operationID` e `AccountMovement` obrigatório.

## Testes e critérios de aceitação

Cada fase deve incluir testes unitários Swift Testing, testes de migração com stores reais temporários e UI tests apenas para fluxos observáveis. A equivalência V1/V2 deve comparar por período, conta, categoria, totais projetados/reais, saldo e estado de pagamentos.

Casos obrigatórios: recorrências mensais/anuais e restantes periodicidades; fevereiro/bissexto; mudança de ano; dias inexistentes; rendimento no mês seguinte; pagamentos parciais; retroatividade; transferências; créditos; poupanças; planeamentos; exclusões; duplicados; migração; backup; reconciliação; inatividade prolongada.

Performance: gerar cenários de 1.000, 10.000, 50.000 e 100.000 movimentos, no mesmo dispositivo/simulador, versão de sistema, configuração Release/Debug e dataset versionado. Medir arranque, mudança de mês, conta corrente, filtros, pagamento, análises, memória e bloqueios com pelo menos 10 repetições, registando mediana, p95 e desvio. A consulta da conta corrente deve depender essencialmente do período selecionado, não do número total de anos; não pode carregar históricos completos, calcular assinaturas globais, materializar recorrências na renderização ou recalcular saldos históricos.

Critérios mensuráveis de baseline: tempo de consulta do período e mudança de mês devem ser reportados separadamente do tempo de recuperação incremental; p95 da consulta normal deve manter-se dentro de uma variação de 20% entre datasets com o mesmo número de movimentos no período, mesmo quando o histórico total cresce; memória adicional e bloqueio do MainActor devem ser registados e não podem crescer linearmente com o histórico fora das operações explicitamente classificadas como manutenção.

Critérios: zero perda/duplicação de dados; IDs preservados; conversão repetível sobre a mesma cópia ou bloqueada com estado explícito; saldo e resumo reconciliáveis; geração idempotente; UI sem regressão funcional; backup antigo importável; testes executados e resultados registados.

Para a conversão única do dispositivo de desenvolvimento, a aceitação é separada em seis cenários:

- **A — instalação nova:** cria diretamente o schema V2, sem entidades V1, conversão ou impacto de arranque relacionado com dados de desenvolvimento;
- **B — conversão:** converte um backup V1 com todos os domínios representados e produz relatório completo;
- **C — importação:** importa o backup V2 numa instalação V2 limpa, preservando IDs, relações, configurações e janela de recorrências;
- **D — build de produção:** não contém dependências de modelos/serviços/conversores V1 nem executa migração automática;
- **E — equivalência:** saldos, pagamentos, créditos, poupanças, transferências, planeamentos e totais mensais equivalem à V1, com diferenças explicadas;
- **F — recuperação:** uma falha deixa o backup original recuperável, descarta a importação incompleta e permite repetir sem duplicados.

## Recuperação de falhas

1. Criar e validar um backup exportado antes da conversão.
2. Calcular checksum e guardar o backup original em localização recuperável e somente leitura.
3. Executar a conversão apenas sobre uma cópia, com marcador de fase, versão e checksum; não marcar concluída antes da validação.
4. Em falha, descartar a cópia V2 incompleta ou restaurá-la como artefacto de diagnóstico; nunca alterar silenciosamente a origem.
5. Repetir a conversão a partir do mesmo backup deve produzir IDs e efeitos idempotentes, sem duplicados.
6. Após sucesso, importar numa instalação V2 limpa, executar reconciliação e gerar relatório antes da limpeza do legado.
7. Nunca apagar a store ou o backup V1 como “correção” automática.
