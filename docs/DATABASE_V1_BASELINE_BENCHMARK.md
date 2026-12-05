# SpendWise — Baseline de performance V1

Data: 2026-12-05. Execução feita sem alterar código funcional ou modelos.

## Ambiente

| Campo | Valor |
| --- | --- |
| Scheme | `MoneyControl Full Tests` |
| Dispositivo | iPhone 13 físico (`iPhone14,5`) |
| Sistema | iOS 27.2.1 (24B156) |
| Arquitetura | arm64 |
| Métrica | `XCTApplicationLaunchMetric` |
| Repetições | 5 |
| Build | configuração usada pelo scheme ativo; não foi criada uma configuração nova |
| Dataset | store existente do dispositivo; não foi executada a geração de massa |

## Resultado medido

| Cenário | Média | Desvio relativo | Valores |
| --- | ---: | ---: | --- |
| Arranque da app V1 | 0,704 s | 1,695% | 0,688758; 0,706666; 0,719980; 0,692409; 0,713118 s |

O teste `MoneyControlUITests/testLaunchPerformance()` passou. O resultado completo foi produzido pelo Xcode em 2026-12-05 14:25:37Z.

## Inventário estático associado

Na inspeção Xcode da árvore atual foram observados: 16 modelos `@Model`, 147 ocorrências de `@Query`, 8 ocorrências de `FetchDescriptor`, e 203 ocorrências de padrões de mutação/contexto reportadas pelo levantamento inicial. Estes números são indicadores de superfície arquitetural, não substituem uma medição de tempo de consulta.

## Limitações e próximos benchmarks

- O scheme normal tinha os quatro testes UI desativados; o scheme existente `MoneyControl Full Tests` foi usado sem editar o projeto.
- O teste de performance de arranque não expõe no resultado resumido o custo isolado de cada `@Query`.
- A ferramenta DEBUG existente gera 5.000, 10.000 ou 20.000 movimentos; não suporta 1.000, 50.000 ou 100.000 sem alteração de código, que não foi autorizada nesta fase.
- Não foram medidos ainda mudança de mês, consulta da conta corrente, filtros, registo de pagamento, análises, memória ou bloqueio do MainActor com datasets controlados.
- A baseline V1 completa deve ser repetida no mesmo dispositivo/simulador, com store limpo e datasets versionados de 1k/10k/50k/100k, pelo menos 10 repetições, mediana, p95, desvio, memória e tempo de MainActor. A geração destes datasets e harness deve ser autorizada como trabalho posterior da Fase 0 ou Fase 1, sem misturar alterações de modelo.

