# SpendWise — Otimização incremental

## Estado em 12 de dezembro de 2026

A branch `refactor/incremental-performance` usa a V2. O teste manual no iPhone começa com uma instalação nova. A importação aceita apenas backups V2. Os testes de restauro de receitas, pagamentos semanais e ocorrências pagas passaram a usar dados V2. A retirada do conversor não altera os ficheiros existentes. As secções anteriores descrevem a evolução histórica. O relatório corrente é [DATABASE_VALIDATION_REPORT.md](DATABASE_VALIDATION_REPORT.md).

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

## Histórico e filtros — 12 de dezembro de 2026

A regressão de Gestão incluiu 101 contas de cada tipo e 101 planeamentos. No iPhone, o aviso de abertura incluiu o mês anterior e hoje, excluindo a despesa flexível. A mediana do mês com 500 mil transações foi de 1,71 ms. O teste do histórico leu 501 identificadores distintos com a mesma data e confirmou o total do período. Os cartões filtrados incluem despesas de páginas posteriores.

## Restauro de pagamentos e planeamentos — 12 de dezembro de 2026

A regressão de pagamentos parciais reproduziu a reversão da parcela errada e passou após recuperar o histórico a partir dos movimentos V2. A Gestão abre a lista original de planeamentos e consulta os totais ao abrir essa lista. O detalhe lê o plano por UUID, com páginas de 100 itens e 200 movimentos.

## Planeamentos V2 — 12 de dezembro

A lista e o detalhe usam os componentes originais com dados V2. Foram validados o saldo e os resumos após a mudança de mês, a reversão direta de efeitos e a ordenação de itens. Release e regressão completa no iPhone passaram com 84 testes de domínio e 12 de interface contabilizados, dos quais dois em cada grupo eram opcionais e foram ignorados. O relatório distingue os testes de domínio da cobertura efetiva da interface.

## Lista de poupanças — 12 de dezembro

O filtro de poupanças fechadas e o cartão original usam dados V2. A consulta de variação mensal só ocorre ao abrir ou atualizar a lista. A regressão dirigida passou nos cinco testes do serviço de ativos e no teste de interface com uma poupança fechada restaurada. A validação continua restrita ao iPhone.

## Poupanças e primeiro arranque

Validado o primeiro arranque V2 com saldo de 125. O teste do detalhe das poupanças percorreu 204 movimentos em três páginas sem duplicação. A edição e a remoção de receitas ligadas a levantamentos foram verificadas após reimportação V2. A pesquisa histórica dos tutoriais ficou registada na matriz de interface.

## Histórico de crédito

Verificada a paginação estável de 203 movimentos de crédito e a variação independente da página visível. O plano de regressão após a integração da lista registou 82 testes de domínio e 15 de interface sem falhas, com os ensaios opcionais desativados.

## Alterações pedidas nas contas e recorrências

Os formulários de conta partilham o seletor de marca. O editor original de créditos aceita cartões com dívida inicial zero. Os seletores de destino nas despesas recorrentes mostram o descritivo e partilham a posição. Verificaram-se os dois ciclos de pagamento automático, o restauro e a reversão do segundo ciclo. Item.swift já não declara modelos de persistência.

## Regressão e carga finais no iPhone

Passaram 84 testes de domínio e 15 testes de interface. O ensaio opcional de carga passou em separado para os cinco volumes. Com 500.000 transações, as medianas foram 1,68 ms para o mês a quente, 1,71 ms para a página seguinte, 0,99 ms para o detalhe de crédito e 0,84 ms para o detalhe de poupança. Os históricos dos ativos têm 72 movimentos cada. Release no simulador e Debug assinado para iPhone passaram. A assinatura foi verificada localmente.

## Ordenação da Conta Corrente

Validadas as sete opções antes da paginação, os grupos prioritários, 205 identificadores sem repetição e a reposição da predefinição pelo menu no iPhone. Passaram 86 testes de domínio e 16 de interface, sem falhas. Release, Debug assinado e o perfil de carga em cinco volumes passaram. Com 500.000 movimentos na base e 100 no mês, a mediana da ordenação foi de 1,99 ms e a da leitura da primeira página de 50 movimentos foi de 1,64 ms.

## Recorrências anuais, semestrais e trimestrais

Corrigida a gravação do mês e a reabertura das despesas flexíveis. A regeneração respeita o mês escolhido e conserva os pagamentos anteriores. Passaram 88 testes de domínio V2 e dois testes de interface específicos no simulador de iPhone. Os dois testes opcionais de carga ficaram fora desta execução. Os detalhes estão no relatório de validação.

## Correções da Conta Corrente e formulários — 13 de dezembro de 2026

A primeira versão desta correção ordenava toda a lista. A revisão posterior fixa Hoje e Em atraso no topo e ordena dentro dos grupos. Flexíveis começa recolhida. O editor de pagamentos apresenta o restante em tempo real. Confirmar e Guardar usam a mesma ação nos formulários de valores. Avisos de validação temporários e transferência com contas distintas. Passaram 88 testes de domínio e 21 de interface no simulador de iPhone, em duas execuções, sem falhas. Quatro testes opcionais não executados. Debug assinado e Release compilados. Avisos de diagnóstico registados no relatório.

## Ordenação por proximidade e secções fixas

Hoje e Em atraso ficam no topo em todas as ordenações. O dia 13 precede o 30 nos pendentes quando hoje é dia 11. Passaram 89 testes de domínio e três de interface específicos no simulador de iPhone. Dois testes opcionais de carga não executados. Compilações Debug e Release concluídas.

## Primeira ocorrência e ano hipotético

Corrigidos o início das novas recorrências, os detalhes anuais em Insights e Poupanças e Créditos, o vínculo das amortizações ao crédito e a apresentação de «Ainda pode gastar». Passaram 91 testes de domínio e três de interface no simulador de iPhone, com dois testes opcionais de carga ignorados. Debug assinado e Release compilados. Evidência e limitações em DATABASE_VALIDATION_REPORT.md.

## Seletor dos meses nas simulações

A seta circular de «Meses considerados» muda de orientação ao abrir e fechar. O teste de interface no simulador de iPhone confirmou a abertura pelo ícone, a exclusão de janeiro com alteração do reforço anual de 2 400 para 2 200, a reposição do total e o fecho pelo título. O seletor é comum ao reforço e à amortização.

## Análises por tipo e ano

Agrupamento mensal e anual por tipo de despesa, repartição entre pago e por pagar, detalhes individuais e navegação pelos anos com movimentos. Atualizados o título e a posição da seta circular de configuração dos meses. Passaram 92 testes de domínio e três de interface no simulador de iPhone. Dois testes de carga opcionais não executados.

## 13 de dezembro de 2026 — histórico de pagamentos e Análises

Os pagamentos manuais usam o instante da confirmação. As compras classificadas em «Como utilizou este crédito» integram «Onde gastou» e as subscrições recorrentes por pagar aparecem em Insights. Validados 93 testes de domínio e três de interface em iPhone simulado. Detalhes e limites em DATABASE_VALIDATION_REPORT.md e DATABASE_MIGRATION_PROGRESS.md.

## 13 de dezembro de 2026 — menu, fecho, histórico e evolução

Retirados «Ler fatura» do menu «+» e «Resumo rápido / Ver todos» da Visão Geral. A opção de fecho ao pagar explica a inclusão da nova parcela. Os cartões identificam os atalhos das simulações. O histórico financeiro lê lançamentos V2 com paginação por origem. O gráfico permite consultar o valor diário, usa uma escala única e distingue o histórico da previsão. Passaram 95 testes de domínio e sete testes de interface direcionados no simulador de iPhone. Evidência em DATABASE_VALIDATION_REPORT.md.

## 13 de dezembro de 2026 — transferências, receitas e navegação para Gestão

Repostos os dois seletores horizontais e a troca de contas, com proteção de saldo insuficiente e identificação da direção no extrato. A receita mostra o orçamento seguinte na lista. Os atalhos de maior poupança e crédito e os registos no final das simulações abrem o detalhe em Gestão. Corrigida a sobreposição dos botões do valor pela barra do teclado em iOS 26.5. No simulador de iPhone com iOS 27 passaram 100 testes de domínio e 32 execuções de interface. Quatro testes opcionais ficaram de fora. Em iOS 26.5 passaram os 100 testes de domínio e oito percursos de interface selecionados. Evidência e avisos em DATABASE_VALIDATION_REPORT.md.
