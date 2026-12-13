# SpendWise — Plano de migração da base de dados V2

## Decisão de 12 de dezembro de 2026

O primeiro teste manual no iPhone parte de uma instalação nova com dados fictícios. Foi retirada a conversão de ficheiros antigos. A importação valida o formato e as referências dos registos V2 antes de substituir dados. Mantêm-se a exportação e o restauro V2 cifrado. As referências a um conversor pessoal nas fases históricas abaixo deixaram de se aplicar. Nenhuma etapa exige eliminar bases de dados ou backups do utilizador.

O schema ativo continua com 18 modelos. Os tipos auxiliares de Item.swift são objetos temporários da interface, sem persistência. A criação e a edição de contas usam o seletor de marcas, os cartões admitem dívida inicial zero e os seletores das despesas recorrentes identificam o destino pela descrição. A validação automática abrange apenas o iPhone. A equivalência integral da interface continua por demonstrar.

## Fases

| Fase | Objetivo | Ficheiros/áreas | Dependências |
| --- | --- | --- | --- |
| 0 | Baseline e inventário | `MoneyControlApp.swift`, `Item.swift`, `MoneyDomain.swift`, testes, scripts de medição, dados de referência | Aprovação da arquitetura; autorizada |
| 1 | Consolidar modelos, contratos e serviços V2 | modelos V2, schema, dinheiro, repositories, serviços financeiros, testes | Fase 0 e decisões `Int64`/`Decimal` |
| 2 | Criar ambiente V2 persistente e isolado | container V2 em disco, configuração DEBUG/testes, store isolada | Fase 1 |
| 3 | Integrar a leitura da conta corrente | `CurrentAccountV2Repository`, `ContentView.swift`, componentes de calendário | Fases 1–2 |
| 4 | Integrar escritas e restantes áreas | transações, contas, créditos, poupanças, planeamentos, auditoria, definições | Fase 3 |
| 5 | Exportação/importação nativas V2 | formato V2 versionado, checksum, importação segura, reconciliação | Fases 1–4 |
| 6 | Conversão temporária V1 → V2 | target/ferramenta isolada, drafts existentes, adaptadores, relatório | Fases 1 e 5; suspensa até V2 funcional |
| 7 | Validação dos dados pessoais convertidos | cópia validada, importação em instalação V2 limpa, equivalência financeira | Fases 5–6 |
| 8 | Regressão, integridade e performance | testes direcionados, suite normal, stores temporárias, benchmarks separados | Fases 3–7 |
| 9 | Limpeza pré-publicação e remoção do legado | target de produção, schema/modelos, queries e serviços antigos | Fases 4–8 e critérios A–F |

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

### Fase 9 — limpeza antes da primeira publicação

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

## Estado de execução canónico — 2026-12-08

Container V2, rotas principais, recorrências incrementais, serviços financeiros,
backup/restore V2 e a suite unitária V2 estão implementados e compilados.
Permanecem executáveis: isolar fisicamente o conversor/legado V1 num target
próprio através do Xcode, auditar consumidores de limites de paginação, executar
build Release/instalação limpa e obter evidência visual comparável. Dados
pessoais, aceitação visual final e publicação continuam fora do âmbito autónomo.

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
### Integração das áreas V2 — estado atual

Como parte da Fase 4, o contexto de repositórios V2 passou a expor consultas limitadas para contas correntes, contas de crédito, contas de poupança e planeamentos. Os repositórios de crédito, poupança e planeamento filtram sempre pelo identificador da área e aplicam limites explícitos; os movimentos não são carregados globalmente para apresentar uma área.

Esta etapa ainda não substitui o fluxo normal. Os repositórios estão disponíveis
para reutilização, mas a integração visual/funcional dos ecrãs originais,
incluindo leituras e escritas, permanece pendente e será validada por área.
### Componentes disponíveis, sem declarar integração

Os componentes V2 transferidos podem ser reutilizados seletivamente: schema,
modelos monetários, repositórios, serviços de transações, pagamentos,
recorrências, transferências, ativos, planeamentos, auditoria, integridade,
backups e drafts de conversão. A sua presença no repositório não constitui
inclusão num target, uso pela UI original, aprovação financeira ou equivalência.

### Evidência da validação na branch incremental-performance

A integração, a compilação, a regressão e os ensaios com bases temporárias são registados em DATABASE_VALIDATION_REPORT.md. A main serve de referência de código e de interface. Por indicação do utilizador, os testes e benchmarks executam exclusivamente a aplicação V2. O pedido de comparação entre arquiteturas não dispõe de medições emparelhadas nas mesmas condições.
