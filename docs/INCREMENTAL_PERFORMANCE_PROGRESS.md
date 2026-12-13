# SpendWise — Otimização incremental

## Estado em 11 de dezembro de 2026

A decisão mais recente do utilizador estabelece `refactor/incremental-performance` como branch da V2 com a interface original e reserva o formato anterior para o restauro. As regras e medições das secções de 9 e 10 de dezembro documentam a etapa histórica anterior. O relatório corrente é [DATABASE_VALIDATION_REPORT.md](DATABASE_VALIDATION_REPORT.md).

A regressão V2 verifica o crédito automático no dia civil agendado, a edição de recebimentos, a reversão ao adiar ou apagar e a reconciliação do histórico após restauro. As medições mais recentes abrangem cinco bases SQLite sintéticas entre 1.000 e 500.000 transações. A validação global da interface e a remoção dos adaptadores antigos continuam abertas.

## Regras da etapa incremental anterior
- Trabalhar exclusivamente em refactor/incremental-performance, criada de main. Preservar todas as outras branches.
- Interface, navegação, formulários, entidades e regras de negócio originais são a referência. Reutilizar MoneyCalculationService e os cálculos originais. Não reimplementar a app nem impor os modelos V2 experimentais.
- Reduzir dados em memória: consultas por mês/data/ID; paginação para listas grandes com ordenação estável, sem truncagem silenciosa. Totais e regras financeiras abrangem todos os registos relevantes, não apenas a página visível.
- Persistir saldos/resumos quando seguro, invalidar apenas períodos afetados. Materializar recorrências apenas com preservação das regras originais.
- Migração dos dados antigos não é requisito; nunca apagar dados automaticamente. Testar com stores isoladas.
- Continuar tarefas independentes quando houver bloqueios. Registar alterações, evidências e próxima ação antes de terminar uma sessão.

## Conversão de 9 e 10 de dezembro de 2026

A referência local é `main` em `81acf34e4f4a071bb345e5054b42da15ef540e0e`. A branch de trabalho incorpora o onboarding simplificado, a confirmação de saldo zero e o cálculo independente dos cartões que foram acrescentados à referência depois da separação. O projeto Xcode passou a incluir `CurrentAccountCardCalculator.swift` no lugar da referência ao assistente removido na main. Os textos e as traduções mantêm-se na versão da main.

### Persistência e leitura

- O contexto principal conserva um observador de `ModelContext.willSave` para gravações explícitas e automáticas. A manutenção identifica as contas antigas pelo estado já gravado e as novas pelo estado pendente. Reconcilia as contas afetadas com as fórmulas de domínio. O arranque reconcilia os três tipos de saldo. Enquanto existem alterações pendentes, os cálculos usam movimentos. As simulações e os gráficos históricos continuam a calcular o subconjunto respetivo.
- `MonthlyProjection` guarda uma linha por mês com rendimentos imputados, despesas, valor em falta e ocorrências identificadas pela transação, mês e dia. O calendário e o fuso horário fazem parte da validade. A lista e o calendário materializam o mês a pedido. Não se geram transações financeiras em duplicado. Os pagamentos e o histórico continuam a ser a fonte de verdade.
- Pagamentos invalidam o mês de referência. Exclusões abrangem também o orçamento de destino do rendimento. Nas alterações de séries, verificam-se os meses já materializados contra a definição anterior e a nova. A próxima leitura reconstrói o período em falta. As cópias de segurança incluem os registos de origem e excluem os dados derivados.
- A conta corrente consulta candidatos do mês, pagamentos, exclusões, recebimentos e histórico por período. O editor e os detalhes usam os identificadores relevantes. Os lembretes usam a janela de cinco meses da main. O cálculo automático verifica cada mês até hoje e só entrega à rotina original de gravação os valores em falta, após concluir as leituras.
- Os históricos de contas, créditos, poupanças e itens de planeamento aplicam limites progressivos de 100 linhas à consulta SwiftData, com uma linha de antecipação. A data, o desempate original por nota ou título quando aplicável e o UUID dão uma ordenação estável. O histórico de crédito mantém o filtro do tipo de utilização, incluindo a categoria residual. As consultas dos totais e as operações de eliminação continuam a abranger todos os movimentos relevantes. Nas listas mensais que expandem uma transação em vários dias, a paginação visual é feita depois da expansão e dos filtros.
- O root deixou de observar permanentemente seis tabelas históricas. Os relatórios cumulativos que exigem todo o histórico partilham as leituras durante o cálculo síncrono e libertam os resultados no ciclo seguinte. Exportação, reposição, reparações e alguns editores ainda precisam de conjuntos completos. A reconciliação de uma conta tem custo proporcional ao seu histórico.

### Validação reproduzível

Usar o esquema `MoneyControl Full Tests`. O esquema `MoneyControl` omite a interface. O alvo usado foi iOS, porque o código da aplicação importa UIKit. O Xcode 27 foi selecionado apenas no processo de compilação.

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild \
  -project MoneyControl.xcodeproj -scheme 'MoneyControl Full Tests' \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.0' \
  -derivedDataPath /private/tmp/SpendWiseIncrementalBuild \
  -parallel-testing-enabled NO test
```

Os testes de interface passam o argumento de depuração `-SpendWiseIsolatedStore`. A regressão de persistência cria uma base SQLite temporária com URL exclusiva, fecha-a e volta a abri-la. Os restantes testes de dados usam bases em memória. Não é necessário utilizar nem apagar a base pessoal.

A suíte de 44 testes unitários passou. Abrange os testes da main, o percurso de 450 pagamentos, transferências e reversões, mudança de titular, rollback, pagamentos semanais parciais, exclusões, imputação futura, resumos após reabertura, alterações e remoção de séries, repetição do processamento automático, planeamentos e paginação com empates de data.

### Medições no simulador

Cada dimensão contém o número indicado de transações e igual número de movimentos, em 60 meses, numa conta. Tempos em milissegundos de uma execução Debug em memória. As colunas de meses medem o conjunto de 12 meses. A última coluna inclui inserir um movimento e gravar.

| Registos por tipo | Reconciliação de arranque | 12 meses sem resumo | 12 meses com resumo | Gravação |
|---:|---:|---:|---:|---:|
| 250 | 1,81 | 6,49 | 0,65 | 2,48 |
| 1 500 | 8,80 | 16,26 | 0,60 | 12,11 |

A reconciliação mede apenas a componente de persistência do arranque. A medição de lançamento da interface usa uma base vazia isolada. Os resultados não constituem uma comparação de velocidade com a main nem uma medição num dispositivo físico. O compilador assinala avisos de isolamento de atores nas rotinas de cálculo em segundo plano.

### Resultado do esquema completo

O Xcode concluiu o esquema `MoneyControl Full Tests` com `TEST SUCCEEDED` no iPhone 18 Pro com iOS 27.0. Passaram 44 testes unitários e 7 execuções de interface, sem falhas. A média de cinco lançamentos foi 1,917 s. O resultado local desta execução ficou em `/private/tmp/SpendWiseIncrementalBuild/Logs/Test/Test-MoneyControl Full Tests-2026.12.10_10-12-39-+0000.xcresult`.

## Auditoria posterior de 10 de dezembro

A revisão identificou a ausência da janela móvel e a reconciliação duplicada no editor. A branch passou a garantir o mês corrente e os doze seguintes, a recuperar lacunas desde o último mês confirmado e a gravar a âncora juntamente com as projeções. Os testes da validação integral e as limitações são registados em `docs/DATABASE_VALIDATION_REPORT.md`.

## Direção definida pelo utilizador em 10 de dezembro

A implementação ativa passa a ser a da worktree V2 original, incluindo as alterações locais desta. A aplicação abre o schema V2. A validação anterior da implementação incremental com entidades originais fica como registo histórico. A nova validação usa serviços V2 e permite dados V1 apenas na entrada de restauro. Os resultados da implementação anterior não certificam esta versão.

## 10 de dezembro de 2026 — integração e regressões na V2

A branch incremental-performance passou a usar o esquema V2 da aplicação. A main de referência mantém o commit 81acf34. As correções de receitas e do restauro ficaram nos commits locais ea4db0f e 8f2b2a5. Os testes usam dados fictícios. A importação de ficheiros antigos é exercitada através da V2.

O simulador confirmou a alteração de valor após recebimento, o adiamento, o crédito único ao vencer e a eliminação com reposição do saldo. O teste de integração reabriu uma base SQLite temporária após mover um vencimento recorrente e verificou a preservação da ocorrência editada. A execução que inclui este cenário passou 59 testes em 22 suites. O restauro foi exercitado com um vencimento já creditado e uma despesa parcialmente paga, seguido de exportação e reimportação V2.

## Validação de recebimentos no iPhone

O teste de interface passou pelo restauro V2 e editou um vencimento de 100 para 125, verificando o saldo de 130. Após apagar o recebimento verificou 5 na conta. O gráfico diário passou a consultar os movimentos efetivos e as ocorrências materializadas dentro da janela apresentada. O teste de domínio cobre o efeito no gráfico antes e depois do adiamento de uma receita.

## Avisos de despesas no iPhone — 12 de dezembro de 2026

A consulta V2 lê as despesas com saldo em aberto por páginas de 128 e inclui o próprio dia. O aviso recupera as secções da main para o mês anterior, meses mais antigos, atrasos do mês e vencimentos de hoje. O campo opcional `wholeMonthExpense` conserva a escolha de uma despesa sem dia através da edição, materialização e exportação. Para ocorrências antigas sem esse campo, usa-se a definição recorrente quando disponível.

A regressão de domínio verificou 144 resultados válidos em 150 linhas, o limite de 60 lembretes, a hora local das 9 horas na véspera e o reagendamento um minuto depois quando essa hora já passou. O teste de restauro confirmou a preservação da despesa flexível. A entrega de notificações pelo sistema operativo continua por verificar.
