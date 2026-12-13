# Validação da base de dados SpendWise

## Âmbito e estado

Validação de 10 a 12 de dezembro de 2026 na branch local `refactor/incremental-performance`. A referência de código e interface é a `main` em `81acf34`. Todos os dados dos ensaios são fictícios. O âmbito atual é uma instalação nova no iPhone e apenas backups V2. Os resultados de conversão de ficheiros antigos documentam uma etapa anterior. A versão atual rejeita esses ficheiros antes de substituir dados.

## Resultado da regressão de 12 de dezembro

A repetição do plano MoneyControl Full Tests terminou com 84 testes de domínio aprovados e dois opcionais ignorados, mais 15 testes de interface aprovados e dois opcionais ignorados. Não houve falhas. A verificação de auditoria confirmou uma criação e um ajuste para duas tentativas do mesmo ajuste. Os dois avisos de dimensão ao focar o teclado decimal e a falha de recolha de diagnósticos por simctl mantiveram-se. O resultado do Xcode foi TEST SUCCEEDED.

Passaram a compilação Release para o simulador de iPhone e a compilação Debug assinada para iOS. A verificação local com codesign --verify --strict confirmou a validade da assinatura. Não se instalou a aplicação em equipamento físico. O identificador é o habitual. Usar apenas uma instalação de teste sem dados pessoais.

A validação dá suporte ao teste manual no iPhone. Continuam por verificar a pesquisa de marcas com um fornecedor real, a equivalência visual de todos os estados e a fluidez por frame. A main continua em 81acf34. O relatório conserva resultados de versões anteriores devidamente separados dos resultados atuais.

## Integridade financeira

- Agendamento com e sem recorrência. Um vencimento de 100 €, numa conta com 5 €, produz 105 €. Editar para 80 € produz 85 €. Editar para 125 € produz 130 €. Adiar a data repõe 5 €. Alcançar a nova data duas vezes produz um único crédito. Eliminar o vencimento repõe 5 € e elimina os movimentos associados.
- Uma série mensal criada através do serviço de recorrências gera o mês corrente e os doze seguintes. Um teste desloca a ocorrência já recebida, fecha a base SQLite, abre outro contentor no mesmo ficheiro e verifica as treze identidades e o saldo.
- Restauro de backup sintético com conta inicial de 200 €, crédito de 100 € já no extrato e despesa de 50 € com 20 € pagos. O saldo esperado é 280 €, com 30 € por pagar. A exportação e reimportação V2 reproduzem esses valores. A eliminação posterior da receita deixa 180 €.
- O restauro de uma despesa semanal de 25 € distribui um pagamento mensal de 95 € pelas cinco segundas-feiras de agosto de 2026. A sequência recebida pelo teste é 25, 25, 25, 20 e 0 €.
- O serviço de resumos exclui ocorrências canceladas ou excluídas. O editor usa as contas persistidas da V2 e a lista distingue uma ocorrência editada da definição recorrente.
- As suites de regressão abrangem transferências, movimentos de crédito e poupança, planeamentos, resumos e histórico. O teste de restauro inválido verifica que o saldo anterior é preservado quando a importação lança um erro.

## Interface e referência

Os testes de interface executados no scheme `MoneyControl Full Tests` cobrem arranque, abertura de contas pela gestão e configurações de lançamento. Na primeira execução completa passaram sete testes de interface. O Git não mostra diferenças em catálogos xcstrings ou recursos lproj relativamente à main. A aplicação também contém textos em Swift, pelo que esta comparação isolada não prova a igualdade de todos os textos ou ecrãs.

## Desempenho da V2

Simulador iOS, configuração Debug, Core Data/SwiftData em SQLite temporário. Cada coluna indica o número de transações, além das entidades auxiliares. Cada mês de consulta mantém 100 transações. A primeira página e a segunda têm 50 linhas cada. Os restantes dados distribuem-se por 70 meses. Um quarto das transações tem histórico e movimento de conta. Reutilizou-se a separação da fixture histórica entre mês de dimensão fixa e histórico crescente e a interpolação linear dos percentis.

Sete repetições por volume. Cada célula contém **mediana / p95 em milissegundos**. Cada repetição abre um novo contentor no mesmo ficheiro. O sistema operativo pode conservar páginas em cache. A medição “primeira abertura” começa na entrada do repositório, e a de análises termina quando o modelo de apresentação recebe os dados.

| Operação | 1.000 | 10.000 | 50.000 | 100.000 | 500.000 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Reabertura de SQLite | 2,81 / 5,98 | 1,92 / 3,28 | 1,75 / 2,94 | 2,85 / 5,28 | 5,29 / 5,32 |
| Primeira abertura do mês | 2,09 / 3,27 | 1,95 / 2,01 | 1,85 / 2,01 | 1,85 / 2,00 | 1,90 / 4,00 |
| Reabertura do mês | 1,74 / 2,08 | 1,66 / 1,69 | 1,65 / 1,74 | 1,60 / 1,70 | 1,61 / 1,63 |
| Mudança de mês | 1,66 / 1,79 | 1,63 / 1,65 | 1,65 / 1,71 | 1,62 / 1,70 | 1,62 / 1,64 |
| Segunda página | 1,67 / 1,91 | 1,62 / 1,63 | 1,62 / 1,66 | 1,60 / 1,63 | 1,64 / 1,65 |
| Criação de despesa | 4,32 / 5,52 | 3,87 / 4,09 | 3,73 / 4,02 | 3,75 / 3,95 | 3,72 / 3,73 |
| Edição da despesa | 3,36 / 4,30 | 3,14 / 3,22 | 3,08 / 3,19 | 3,02 / 3,13 | 3,00 / 3,16 |
| Pagamento com atualização de saldo | 3,93 / 6,85 | 3,69 / 3,84 | 3,61 / 3,68 | 3,56 / 3,69 | 3,53 / 3,98 |
| Reversão do pagamento | 3,88 / 5,07 | 3,72 / 3,80 | 3,59 / 3,70 | 3,53 / 4,01 | 3,54 / 3,61 |
| Eliminação da despesa | 3,29 / 4,85 | 3,16 / 3,29 | 3,12 / 3,19 | 3,05 / 3,11 | 3,05 / 3,08 |
| Leitura de saldos | 0,08 / 0,12 | 0,07 / 0,08 | 0,07 / 0,08 | 0,07 / 0,07 | 0,07 / 0,07 |
| Carregamento dos dados das análises | 0,65 / 1,71 | 0,61 / 0,62 | 0,61 / 0,63 | 0,59 / 0,59 | 0,58 / 0,59 |
| Manutenção da janela de recorrências | 4,26 / 10,71 | 4,57 / 8,92 | 6,54 / 10,29 | 8,87 / 12,75 | 27,90 / 41,11 |

| Transações | Ficheiros da base (MiB) | Pico do processo (MiB) | CPU das sete repetições (s) |
| ---: | ---: | ---: | ---: |
| 1000 | 1,23 | 370,66 | 0,32 |
| 10000 | 6,10 | 372,03 | 0,24 |
| 50000 | 22,71 | 375,75 | 0,25 |
| 100000 | 45,88 | 380,33 | 0,26 |
| 500000 | 230,82 | 380,33 | 0,40 |

O pico de memória é cumulativo no processo do runner e inclui a geração. O tempo de CPU exclui a geração. A duração da consulta quente do mês passou de 1,74 para 1,61 ms entre os extremos. A manutenção da janela passou de 4,26 para 27,90 ms, o que motivou a indexação da pesquisa de ocorrências editadas.

O teste de lançamento com uma base isolada vazia mediu 1,946 s de média em cinco lançamentos da aplicação. Os dados guardados da main referem-se a um iPhone físico com um conjunto diferente. Uma percentagem entre esses ambientes não mediria o efeito da conversão.

## Repetição após indexar as ocorrências editadas

Mesma fixture, simulador e protocolo. Tempos em milissegundos. A variação refere-se à mediana.

| Transações | Mediana anterior | Mediana após índice | p95 após índice | Variação |
| ---: | ---: | ---: | ---: | ---: |
| 1000 | 4,26 | 4,30 | 10,13 | 0,81% |
| 10000 | 4,57 | 3,97 | 7,78 | -13,06% |
| 50000 | 6,54 | 3,81 | 8,16 | -41,73% |
| 100000 | 8,87 | 3,83 | 7,82 | -56,85% |
| 500000 | 27,90 | 3,84 | 10,03 | -86,22% |

A compilação Release para o simulador passou em 11 de dezembro. Um teste adicional restaurou uma receita cujo extrato continha o crédito mas cujo estado ainda era pendente. A V2 recuperou o saldo e o estado, preservou a identidade do histórico e manteve um único movimento. Outro teste provocou uma falha depois do débito ao tentar creditar uma poupança inexistente. A leitura num contexto novo confirmou a reposição do saldo e a ausência de pagamentos parciais gravados.

## Arranque e scroll com histórico preenchido

O XCTest lançou a aplicação cinco vezes por volume no iPhone 18 Pro simulado, com o processo terminado entre lançamentos. A base SQLite continha 100 transações no mês corrente em todos os volumes. O primeiro intervalo termina quando o teste encontra o elemento de acessibilidade do ecrã principal. O segundo mede um gesto de subida e outro de descida, incluindo o tempo de sincronização do XCTest. São tempos de interação em segundos. A duração dos gestos não permite inferir frames perdidos. A cache de ficheiros do sistema operativo pode permanecer quente.

| Transações | Primeiro lançamento | Mediana de lançamento | p95 de lançamento | Mediana dos gestos | p95 dos gestos |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 1000 | 5,95 | 4,45 | 5,66 | 3,19 | 3,19 |
| 10000 | 4,58 | 4,43 | 4,56 | 3,19 | 3,20 |
| 50000 | 4,64 | 4,46 | 4,61 | 3,19 | 3,20 |
| 100000 | 4,68 | 4,51 | 4,71 | 3,20 | 3,22 |
| 500000 | 5,81 | 5,05 | 5,78 | 3,19 | 3,24 |

## Saldos e nova medição de 11 de dezembro

O recebimento no dia 10 foi verificado no início do dia civil, mesmo quando o agendamento indica as 15h. O teste cobre também a mudança da conta de destino e a eliminação do vencimento. Um pagamento de 20 € em fevereiro relativo a uma despesa de janeiro deixa os 200 € de janeiro intactos, fecha fevereiro com 180 € e abre março com 180 €. A reversão repõe os 200 € em ambos os meses.

A série seguinte usa os saldos mensais pela data efetiva de movimento, resumos para todos os 72 meses e um movimento mensal de crédito, poupança e planeamento com auditoria. Sete repetições por volume em bases V2 isoladas. A geração fica fora das durações das operações e integra o pico de memória do processo. O simulador partilhou recursos do anfitrião com outras validações durante parte desta execução.

| Operação (mediana / p95, ms) | 1000 | 10000 | 50000 | 100000 | 500000 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Reabertura de SQLite | 2,05 / 2,89 | 1,90 / 4,45 | 5,23 / 5,30 | 1,94 / 5,42 | 2,59 / 8,40 |
| Primeira abertura do mês | 1,84 / 2,72 | 1,87 / 1,96 | 1,73 / 1,84 | 1,94 / 2,02 | 2,93 / 9,06 |
| Reabertura do mês | 1,61 / 1,70 | 1,66 / 1,66 | 1,58 / 1,62 | 1,63 / 1,70 | 2,27 / 4,51 |
| Mudança de mês | 1,56 / 1,68 | 1,62 / 1,64 | 1,60 / 1,62 | 1,64 / 1,71 | 2,31 / 4,02 |
| Segunda página | 1,56 / 1,71 | 1,63 / 1,64 | 1,59 / 1,61 | 1,63 / 1,72 | 2,30 / 3,99 |
| Criação | 3,90 / 4,85 | 4,03 / 4,21 | 3,70 / 3,85 | 3,87 / 4,33 | 5,62 / 9,84 |
| Edição | 3,02 / 3,24 | 3,13 / 3,35 | 2,95 / 3,03 | 3,07 / 3,27 | 4,65 / 8,18 |
| Eliminação | 3,08 / 3,46 | 3,21 / 3,32 | 3,02 / 3,05 | 3,13 / 3,27 | 4,20 / 5,76 |
| Pagamento | 5,47 / 7,47 | 5,88 / 6,75 | 5,40 / 6,36 | 5,61 / 6,60 | 8,53 / 11,61 |
| Reversão | 5,51 / 5,70 | 5,92 / 6,02 | 5,46 / 5,51 | 5,68 / 5,99 | 7,92 / 11,50 |
| Leitura de saldos | 0,07 / 0,08 | 0,07 / 0,07 | 0,07 / 0,07 | 0,07 / 0,07 | 0,12 / 0,31 |
| Análises | 2,23 / 2,40 | 2,26 / 2,31 | 2,18 / 2,19 | 2,22 / 2,32 | 2,90 / 7,57 |
| Recorrências | 4,98 / 9,65 | 5,35 / 8,88 | 4,85 / 8,61 | 5,18 / 8,77 | 7,41 / 18,69 |

| Transações | SQLite e auxiliares (MiB) | Pico do processo (MiB) | CPU das sete repetições (s) |
| ---: | ---: | ---: | ---: |
| 1000 | 1,39 | 371,03 | 0,28 |
| 10000 | 5,37 | 376,70 | 0,28 |
| 50000 | 23,84 | 410,67 | 0,26 |
| 100000 | 48,04 | 452,39 | 0,28 |
| 500000 | 237,82 | 452,39 | 0,43 |

## Regressão de interface e orçamento

O mesmo teste abriu Contas pelo terceiro separador no iPhone e pelo menu lateral no iPad. Ambas as execuções registaram sete testes de interface com sucesso e dois testes de carga opcionais ignorados. A inspeção das capturas de arranque em inglês revelou a descrição portuguesa da lista vazia e um ícone diferente do original. A correção usa as chaves de tradução e o calendário da `main`. As quatro configurações de arranque de cada dispositivo passaram com uma asserção explícita sobre a descrição em inglês.

O cartão do orçamento foi exercitado com 200 € em conta, dos quais 100 € já recebidos pertencem ao orçamento de janeiro. Com 30 € ainda por receber e 20 € por pagar em dezembro, o valor disponível de dezembro é 110 €. Janeiro parte de 110 €, incorpora os 100 € reservados e desconta 50 € de despesas. O teste lê uma página de uma só linha para confirmar que a paginação da lista não altera o resultado.

A edição de uma série preserva os metadados e aplica a conta e a regra de orçamento aos movimentos futuros. O teste da janela verifica o resumo do mês de imputação da última receita materializada. O detalhe de conta voltou a usar os botões e títulos da referência e consulta o extrato por páginas de 100 movimentos.

## Recuperação de recibos V2 sem movimento de conta

Testaram-se dois backups V2 sintéticos de uma conta com 5 € iniciais e um vencimento de 100 €. Num ficheiro o recebimento constava do histórico, no outro constava apenas do valor recebido na transação. Em ambos faltava o movimento de conta. A importação recuperou o movimento e o histórico necessários. Duas importações sucessivas deixaram exatamente um recebimento e 105 € na conta. Eliminar o vencimento restaurado repôs os 5 €. A regressão de domínio terminou sem falhas em 23 suites, com 71 testes contabilizados pelo Xcode, incluindo dois testes de carga opcionais ignorados nessa execução.

## Cobertura em aberto

A paridade visual integral requer evidência comparável para iPhone e iPad, incluindo estados preenchidos. A duração de frames durante o scroll continua por medir. A V2 mantém tipos antigos em adaptadores de apresentação. A verificação de produção continua aberta.

## Restauro e edição pelo ecrã original no iPhone

O XCTest restaurou em memória um backup V2 sintético com um vencimento de 100 já recebido, sem o correspondente movimento de conta. Abriu a linha «Received», alterou o valor para 125 no editor original, confirmou o saldo de 130 e eliminou a receita pela lista. O saldo regressou a 5 e a lista ficou vazia. O percurso usa o serviço real de importação. O seletor de ficheiros do sistema fica fora deste teste. A validação em curso está limitada ao iPhone por indicação do utilizador. No ensaio anterior em iPad, o XCTest introduziu 125 mas não conseguiu acionar o botão de confirmação com o teclado aberto.

## Regressão no iPhone após a integração do editor e das séries

Compilação Release aprovada. O Xcode registou 73 testes de domínio em 23 suites, incluindo o perfil de desempenho com sete repetições por volume. O gerador opcional de bases para os testes de lançamento permaneceu desativado nesta execução. Os tempos do repositório estão em milissegundos, apresentados como mediana / p95.

| Transações | Reabertura do mês | Segunda página | Janela de recorrências |
| ---: | ---: | ---: | ---: |
| 1 000 | 1,65 / 1,68 | 1,65 / 1,70 | 5,44 / 10,35 |
| 10 000 | 1,70 / 1,73 | 1,65 / 1,69 | 5,39 / 10,24 |
| 50 000 | 1,66 / 1,70 | 1,64 / 1,67 | 5,24 / 9,91 |
| 100 000 | 1,67 / 1,78 | 1,69 / 1,90 | 5,63 / 10,68 |
| 500 000 | 1,62 / 1,67 | 1,68 / 1,70 | 4,98 / 9,52 |

O benchmark de análises cronometra o carregamento do modelo de apresentação. O gráfico diário é carregado a pedido e tem cobertura funcional separada. A compilação Release em paralelo pode ter influenciado os primeiros volumes.

A suite de interface do iPhone executou oito testes com sucesso e ignorou os dois testes de carga de interface opcionais. O teste de edição e eliminação do vencimento restaurado voltou a passar nesta execução completa.

## Avisos de despesas no iPhone — 12 de dezembro de 2026

A consulta V2 lê as despesas com saldo em aberto por páginas de 128 e inclui o próprio dia. O aviso recupera as secções da main para o mês anterior, meses mais antigos, atrasos do mês e vencimentos de hoje. O campo opcional `wholeMonthExpense` conserva a escolha de uma despesa sem dia através da edição, materialização e exportação. Para ocorrências antigas sem esse campo, usa-se a definição recorrente quando disponível.

A regressão de domínio verificou 144 resultados válidos em 150 linhas, o limite de 60 lembretes, a hora local das 9 horas na véspera e o reagendamento um minuto depois quando essa hora já passou. O teste de restauro confirmou a preservação da despesa flexível. A entrega de notificações pelo sistema operativo continua por verificar.


O XCTest abriu o aviso «Expenses to pay» no iPhone com um backup sintético. Confirmou as secções do mês anterior e de hoje, os nomes das duas despesas e a ausência da despesa flexível. A compilação Release passou. A suite de interface executou nove testes com sucesso e ignorou os dois ensaios de carga opcionais.

## Filtros e totais da Gestão

A lista de despesas, o cartão e a discriminação aplicam o mesmo critério quando a opção de filtrar cartões está ativa. O teste apresentou apenas a primeira de três linhas, procurou «agua» e encontrou duas despesas «Água» nas páginas seguintes. Com 3 € já pagos em 20 €, o valor em aberto e o desconto no orçamento foram ambos de 17 €. Desativar a opção repôs 27 €.

O ecrã de Gestão usava uma coleção vazia para contar contas e os modelos de apresentação liam no máximo 100 registos. O teste criou 101 contas de cada tipo e 101 planeamentos. Todas as contagens passaram e o total das contas à ordem foi de 101 €.

### Nova medição após a alteração da Gestão

O ensaio V2 no simulador de iPhone usou sete repetições por volume. Mediana / p95 em milissegundos. Houve compilação Release em paralelo, pelo que a comparação de tempos entre execuções tem essa limitação.

| Transações | Reabertura do mês | Segunda página | Janela de recorrências |
| ---: | ---: | ---: | ---: |
| 1 000 | 1,72 / 1,90 | 1,69 / 2,07 | 5,62 / 11,17 |
| 10 000 | 1,71 / 1,74 | 1,68 / 1,70 | 5,30 / 15,01 |
| 50 000 | 1,71 / 1,77 | 1,72 / 1,79 | 5,34 / 10,20 |
| 100 000 | 1,73 / 1,75 | 1,75 / 1,82 | 5,41 / 10,20 |
| 500 000 | 1,71 / 1,82 | 1,74 / 1,77 | 5,03 / 10,30 |

## Histórico e filtros — 12 de dezembro de 2026

Na última regressão do iPhone, o Xcode contabilizou 78 testes de domínio em 23 suites, com dois testes opcionais ignorados. Na interface passaram nove testes e foram ignorados dois ensaios de carga. A compilação Release terminou com sucesso. Os cinco volumes da tabela anterior foram medidos numa execução separada, antes da alteração do histórico.

O histórico de movimentos tinha um limite de 500 entradas que também afetava o total. A consulta é agora iniciada ao abrir o histórico. A lista pede 100 linhas por página e o total percorre os valores do intervalo em lotes de 200. Um teste inseriu 501 movimentos à mesma hora com valores alternados de +1 e −1 e outro no limite final exclusivo. A primeira consulta de 500 e a seguinte de uma linha devolveram 501 identificadores distintos e o total dos valores absolutos foi 501. O teste verifica a paginação do repositório, ficando por confirmar a deslocação até ao fim do histórico no ecrã preenchido.

## Restauro de pagamentos e planeamentos — 12 de dezembro de 2026

O teste de pagamentos parciais reproduziu a falha antes da correção. Uma conta de 100 € tinha uma fatura de 50 € e dois débitos de 10 € e 20 €. O extrato conservava ambos, mas faltava o histórico da segunda parcela. A reversão atingia a primeira parcela. O restauro passou a recuperar a data, a conta, a nota e o identificador do efeito, preservando também o UUID referido na auditoria. As duas variantes testadas retiraram a última entrada ou ambas. Depois de duas importações, reverter 20 € deixou 90 € na conta e 40 € em aberto. Reverter os 10 € restantes repôs 100 € e removeu os movimentos e o histórico associados. O teste de restauro de um pagamento agregado também confirmou a reversão após a reimportação do backup cifrado.

A lista de planeamentos voltou a usar a imagem, o estado vazio, a ordenação, os cartões, o menu de contexto e o formulário da referência. O teste em iPhone abriu o editor de um planeamento restaurado de 200 €, cancelou e eliminou o planeamento pelo menu. A lista apresentou o estado vazio. A criação de uma viagem gerou os itens sugeridos em português ou inglês conforme o idioma. A consulta do detalhe localizou o 101.º planeamento, e as páginas seguintes completaram 101 itens e 201 movimentos sem repetir identidades.

Um planeamento V2 restaurado continha um débito de 30 € da conta e um levantamento de 20 € da poupança. Eliminar o movimento e o item repôs os saldos de 100 € e 50 €, respetivamente, e removeu a despesa e o pagamento associados. O detalhe dos planeamentos e o editor de movimentos ainda requerem comparação integral com a main.

A compilação Release para iPhone passou. Na execução completa, o Xcode contabilizou 81 testes de domínio em 23 suites e 12 de interface. Dois testes de domínio e dois de interface eram opcionais e foram ignorados. Os restantes passaram. Numa execução dirigida posterior, passaram os seis testes de planeamentos e o teste de interface ampliado. Este último guardou a alteração de «Travel» para «Renovation», confirmou que o cartão mantinha o orçamento de 200 e eliminou o planeamento. O teste de falha introduziu uma referência de poupança inexistente depois de um débito válido. O contexto ficou sem alterações pendentes e uma nova leitura confirmou os 80 € na conta, o débito, o planeamento e o movimento originais.

## Detalhe e movimentos dos planeamentos no iPhone — 12 de dezembro

O detalhe voltou a usar os componentes originais da main em 81acf34. O teste de interface restaurou um plano de 200, abriu um item com orçamento de 100 e verificou o movimento de 45. Abriu o formulário «New movement», confirmou a secção «Affect SpendWise» e cancelou. De volta à Gestão, alterou o tipo para «Renovation», verificou o orçamento e eliminou o plano. Este teste não confirma visualmente todos os estados nem conclui o débito pelo formulário.

A regressão de domínio criou um débito de 30 € em janeiro sobre um saldo de 100 €. Repetir a criação manteve 70 €. A mudança inválida de origem foi revertida. Alterar o movimento para 15 € em fevereiro deixou 85 € e uma só despesa paga. O resumo de janeiro ficou a zero e o de fevereiro registou 15 € pagos e −15 € de fluxo de caixa. Alterar um levantamento de 5 € para 7 € manteve um só movimento de poupança. Apagar o item repôs os dois saldos e os resumos, verificados num novo contexto.

Uma segunda regressão confirmou que reverter diretamente o pagamento ou eliminar o levantamento deixa os registos do planeamento independentes. Eliminar depois o plano não volta a creditar o dinheiro. Foram verificados a ordenação de itens, o orçamento inicial de zero e os totais de 101 itens e 201 movimentos antes de carregar a segunda página.

A compilação Release e a regressão completa no simulador de iPhone passaram. O Swift Testing contabilizou 84 testes em 23 suites, incluindo dois opcionais ignorados. O XCTest contabilizou 12 testes de interface, dois ignorados e zero falhas. O log registou uma falha de localização de simctl na recolha de diagnósticos após os testes. O xcodebuild terminou com código 0. Não houve execução em iPad nem arranque de uma base V1.

## Carga após a integração dos planeamentos

O teste profile(transactionCount:) passou nos cinco volumes em SQLite isolado no simulador de iPhone. A configuração Debug fez sete repetições por volume. O planeamento tinha um item com 72 movimentos de 1,25 €, distribuídos por 72 meses. Cada repetição verificou o total de 90 € no plano e no item. A tabela apresenta mediana / p95 em milissegundos.

| Transações | Mês a quente | Página seguinte | Reversão | Lista de planos | Detalhe do plano | Janela de recorrências |
|---:|---:|---:|---:|---:|---:|---:|
| 1000 | 1,75 / 2,05 | 1,67 / 1,85 | 6,32 / 7,36 | 0,90 / 1,83 | 1,44 / 2,14 | 5,58 / 11,68 |
| 10000 | 1,58 / 1,63 | 1,60 / 1,63 | 5,48 / 6,00 | 0,85 / 0,94 | 1,40 / 1,48 | 4,81 / 9,28 |
| 50000 | 1,59 / 1,61 | 1,65 / 1,66 | 5,43 / 5,51 | 0,82 / 0,84 | 1,34 / 1,37 | 4,80 / 9,15 |
| 100000 | 1,59 / 1,62 | 1,64 / 1,65 | 5,46 / 5,49 | 0,81 / 0,83 | 1,35 / 1,39 | 4,84 / 9,25 |
| 500000 | 1,67 / 1,70 | 1,71 / 1,72 | 5,72 / 6,19 | 0,86 / 4,02 | 1,41 / 1,51 | 5,00 / 11,30 |

De 1.000 para 500.000 transações, a mediana da consulta a quente variou -4,45%. A amostra mede o efeito de aumentar o histórico geral mantendo fixa a dimensão do planeamento. Não mede o desempenho de um plano com centenas de milhares de movimentos. A comparação é interna à V2. A main serviu de referência estática por indicação do utilizador.

## Poupanças após restauro — 12 de dezembro

O teste de interface no iPhone restaurou uma poupança fechada com 100 de abertura, 5 de depósito e meta de 200. A lista começou vazia e mostrou a poupança após ativar «Show closed». O cartão apresentava o saldo de 105, a meta de 200 e apenas 5 de variação mensal. O teste abriu o editor de criação e cancelou. A regressão de domínio excluiu um depósito anterior e o saldo inicial do cálculo do mês, somou um depósito de 8 e um levantamento de 3 e verificou a variação de 5. Confirmou também a proteção contra a eliminação sem confirmação e a manutenção do registo independente de planeamento após eliminação confirmada em memória.

## Instalação nova e restauro exclusivo da V2

Em 12 de dezembro retirou-se o importador de ficheiros antigos e o código de conversão experimental. Os testes de ocorrências semanais, pagamentos, pausa de receitas e reimportação passaram a criar dados V2. Foram retirados sete testes exclusivos das ferramentas de conversão. Os 11 testes do serviço de backup passaram, incluindo a rejeição de um formato desconhecido antes de substituir dados e a reimportação com palavra-passe.

A compilação Debug para generic/platform=iOS foi assinada para com.skyIsTheLimit.MoneyControl. A verificação local com codesign --verify --strict passou e o produto indica iOS mínimo 26.0. O identificador é o habitual. Executar no mesmo dispositivo com uma aplicação já instalada pode substituir essa aplicação e reutilizar os dados existentes. Não foi feita qualquer instalação no equipamento do utilizador. Uma compilação de controlo com identificador alternativo só foi possível sem assinatura por ausência de perfil próprio.

A compilação Release no simulador passou. Após a retirada do conversor, o Xcode contabilizou 78 testes de domínio em 19 suites e 13 testes de interface com zero falhas. Dois testes opcionais em cada grupo foram ignorados. A recolha de diagnósticos registou um aviso sobre simctl no final, sem alterar o resultado. O ensaio de carga dos planeamentos precede a mudança na importação e a integração do cartão de poupanças. Os tempos dessa tabela referem-se à revisão medida.

A instalação nova é apropriada para ensaios com dados fictícios. A paridade integral e a preparação para produção continuam em aberto. Item.swift ainda declara modelos antigos fora do schema em uso e há caminhos de créditos e poupanças que têm de ser convertidos integralmente.

## Primeiro arranque e transferências para a Conta Corrente

Em 12 de dezembro, dois testes de persistência e um de interface verificaram a instalação nova com saldo inicial de 125, a reabertura sem duplicar a conta nem os lançamentos e a janela de 13 meses. A primeira tentativa de interface fixava a preferência de boas-vindas nos argumentos de arranque. A correção usa preferências isoladas por execução em Debug. No ensaio seguinte, o plano completo contabilizou 79 testes de domínio e 14 de interface, dois opcionais ignorados em cada grupo e zero falhas. A compilação Release no simulador e a compilação assinada para iPhone passaram nessa revisão.

A consulta de detalhe da poupança lê páginas de 100 movimentos por data e identificador. O teste percorreu 204 movimentos sem repetição, com datas iguais, e verificou os saldos de fecho de dois meses e a exclusão de lançamentos futuros do mês corrente. O teste de interface abriu o resumo, a evolução e o formulário de movimento com pré-visualização do saldo. O ensaio dirigido teve 15 testes de domínio e um de interface sem falhas.

A comparação com a main revelou que eliminar a receita associada ao levantamento também devia devolver o montante à poupança. O teste de domínio verifica agora os dois sentidos da operação com reimportação V2, adiamento, regresso à data atual, alteração de valor e eliminação. Valida saldos finais de 100 na poupança e 5 na conta e rejeita uma edição acima do saldo disponível. Os dois percursos passaram.

## Créditos no iPhone

Depois da correção bidirecional das poupanças, o plano completo registou 81 testes de domínio em 19 suites e 14 de interface, sem falhas. Após a integração da lista de créditos, os totais mensais, o editor original de créditos e os índices de data e de conta, a nova execução registou 82 testes de domínio em 19 suites e 15 de interface, sem falhas. Os testes opcionais de carga e de deslocamento ficam fora destas execuções. O Xcode registou um aviso de dimensão de frame ao focar o teclado decimal na instalação e na edição da receita, e um aviso do simctl na recolha final de diagnósticos.

O teste de interface restaurou uma dívida inicial de 100 e um aumento de 5, com limite de 200. Confirmou que o crédito liquidado se mantém oculto até ativar o filtro e que a variação indicada é 5. Abriu e cancelou o formulário de criação. O teste de domínio percorreu 203 registos em três páginas sem duplicar identificadores, excluindo o saldo inicial e um movimento do mês seguinte da variação. A eliminação confirmada foi validada num contexto novo, preservando a despesa e a série sem referências ao crédito. Estes resultados antecedem as alterações ao atalho da Conta Corrente.

## Contas, cartões e despesas recorrentes — 12 de dezembro

A referência das contas e créditos foi a main 81acf34, consultada sem a executar. Substituiu-se a seleção de cor por Personalizar ícone nos dois formulários de conta. A seleção tem um símbolo de recurso. O teste de domínio criou uma conta de 125 €, preservou a marca ao atualizar metadados, reimportou um backup V2 e removeu a marca sem alterar o saldo. Na interface do iPhone abriu a pesquisa sem enviar nomes de conta ao serviço externo e confirmou a alteração de nome. A disponibilidade de imagens de fornecedores externos não foi ensaiada.

Um segundo teste no iPhone confirmou a abertura do detalhe original do crédito, a evolução da dívida, o formulário de movimento e o regresso à lista. Criou um cartão sem introduzir dívida, editou a descrição através do menu e verificou o novo título. A exceção ao valor mínimo aplica-se apenas aos cartões.

O terceiro teste abriu uma nova despesa recorrente em Gestão, com dois créditos e duas poupanças de nomes iguais. Verificou a distinção pelas descrições, a mudança de seletor e a posição vertical com tolerância de três pontos. O serviço de recorrências foi ainda testado separadamente com pagamento automático. Todos os valores da tabela estão em euros.

| Momento | Conta | Poupança selecionada | Dívida selecionada |
|---|---:|---:|---:|
| Abertura | 500 | 10 | 100 |
| Primeiro depósito de 25 e amortização de 30 | 445 | 35 | 70 |
| Segundo ciclo e repetição na mesma data | 390 | 60 | 40 |
| Reimportação V2 | 390 | 60 | 40 |
| Reversão dos dois pagamentos do segundo ciclo | 445 | 35 | 70 |

O pagamento pendente pelo atalho de crédito preservou o saldo e a dívida. O pagamento confirmado reduziu ambos em 10 €. Um adiantamento de 10 € aumentou ambos pelo mesmo valor, a edição para 5 € reduziu o efeito e a eliminação do adiantamento e da despesa paga repôs os saldos iniciais. A reconciliação da conta passou.

Na regressão seguinte, o teste de idempotência do ajuste de saldo ainda esperava apenas um evento de auditoria. Com a reposição do registo de criação da conta, passou a verificar separadamente uma criação e um ajuste para duas tentativas com a mesma operação.

## Medição final V2 com contas, créditos e poupanças

O perfil opcional passou nos cinco volumes, com sete repetições em Debug no simulador de iPhone. Os tempos representam mediana / p95 em milissegundos. Os testes usam bases SQLite sintéticas isoladas e verificam os saldos de crédito de 216 € e de poupança de 360 €, com 72 movimentos em cada histórico. O mês consultado tem 100 transações. As listas usam o mês de referência da base. O detalhe mede a leitura e a preparação dos dados, sem a renderização no ecrã.

| Transações | Mês a quente | Página seguinte | Lista de créditos | Detalhe crédito | Lista de poupanças | Detalhe poupança |
|---:|---:|---:|---:|---:|---:|---:|
| 1000 | 1,67 / 1,74 | 1,67 / 1,69 | 0,18 / 0,46 | 1,03 / 1,09 | 0,16 / 0,19 | 0,87 / 0,91 |
| 10000 | 1,66 / 1,80 | 1,65 / 1,75 | 0,18 / 0,20 | 1,01 / 1,07 | 0,15 / 0,17 | 0,86 / 0,88 |
| 50000 | 1,66 / 1,67 | 1,64 / 1,66 | 0,17 / 0,17 | 0,99 / 1,00 | 0,15 / 0,15 | 0,85 / 0,87 |
| 100000 | 1,70 / 1,75 | 1,71 / 1,77 | 0,18 / 0,20 | 1,03 / 1,07 | 0,16 / 0,17 | 0,88 / 0,91 |
| 500000 | 1,68 / 1,78 | 1,71 / 1,73 | 0,17 / 0,31 | 0,99 / 1,02 | 0,15 / 0,16 | 0,84 / 0,85 |

| Transações | Reabertura | Primeira consulta | Mudar mês | Saldos | Análise | Janela de recorrências |
|---:|---:|---:|---:|---:|---:|---:|
| 1000 | 1,64 / 1,98 | 1,88 / 2,77 | 1,67 / 1,69 | 0,08 / 0,09 | 2,33 / 2,37 | 5,25 / 9,77 |
| 10000 | 1,61 / 1,99 | 1,85 / 4,13 | 1,65 / 1,82 | 0,08 / 0,08 | 2,31 / 2,44 | 5,13 / 10,01 |
| 50000 | 1,60 / 1,75 | 1,84 / 1,89 | 1,64 / 1,68 | 0,08 / 0,08 | 2,27 / 2,33 | 5,01 / 9,58 |
| 100000 | 1,70 / 1,80 | 1,95 / 2,10 | 1,72 / 1,79 | 0,08 / 0,09 | 2,34 / 2,40 | 5,27 / 9,74 |
| 500000 | 1,56 / 2,03 | 1,85 / 14,70 | 1,68 / 1,73 | 0,08 / 0,08 | 2,26 / 2,28 | 5,03 / 12,80 |

| Transações | Criar | Editar | Eliminar | Pagar | Reverter | Lista de planos | Detalhe plano |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 1000 | 4,04 / 4,76 | 3,19 / 3,28 | 3,26 / 3,81 | 5,75 / 7,19 | 5,91 / 6,18 | 0,89 / 0,94 | 1,44 / 1,82 |
| 10000 | 4,18 / 4,44 | 3,15 / 3,28 | 3,13 / 3,49 | 5,63 / 7,14 | 5,73 / 6,04 | 0,87 / 0,95 | 1,45 / 1,50 |
| 50000 | 4,40 / 4,42 | 3,05 / 3,13 | 3,09 / 3,15 | 5,58 / 6,41 | 5,69 / 5,78 | 0,86 / 0,88 | 1,41 / 1,44 |
| 100000 | 4,17 / 4,60 | 3,16 / 3,43 | 3,20 / 3,53 | 5,75 / 6,76 | 6,05 / 6,42 | 0,91 / 0,97 | 1,46 / 1,53 |
| 500000 | 4,34 / 4,53 | 3,08 / 3,16 | 3,13 / 3,20 | 5,60 / 6,58 | 5,71 / 5,90 | 0,86 / 5,40 | 1,41 / 1,44 |

| Transações | Ficheiros SQLite em MiB | Pico RSS em MiB | CPU em segundos |
|---:|---:|---:|---:|
| 1000 | 0,93 | 373,41 | 0,33 |
| 10000 | 5,00 | 379,02 | 0,32 |
| 50000 | 23,42 | 412,25 | 0,31 |
| 100000 | 46,59 | 453,83 | 0,33 |
| 500000 | 236,17 | 680,72 | 0,32 |

A variação da mediana da consulta a quente entre 1.000 e 500.000 transações foi de 0,13%. A amostra mantém fixos o número de registos do mês e o tamanho dos dois históricos de ativos. O RSS mede o máximo acumulado do processo incluindo a preparação dos dados. O CPU corresponde às sete repetições após a preparação. Reabrir o contentor não representa um arranque a frio do dispositivo. A comparação é interna à V2, sem execução da main.

## Ordenação da lista da Conta Corrente

Anteriormente a consulta paginava por data crescente e o ecrã reordenava apenas as linhas carregadas. Um movimento de outra página podia deslocar as linhas anteriores. A correção ordena as chaves do mês antes da paginação e conserva os identificadores para as páginas seguintes. Os grupos de atrasados, hoje e despesas flexíveis permanecem no topo. A ordenação aplica-se dentro de cada grupo e na lista restante.

| Opção | Critério verificado |
|---|---|
| Por pagar e pagas, mais recente primeiro | Pendentes, despesas pagas e receitas recebidas, cada grupo por dia decrescente |
| Predefinição | Pendentes por dia decrescente, despesas pagas e receitas recebidas por dia crescente |
| Data, mais recente ou mais antiga | Dia civil na direção escolhida e nome como desempate |
| Valor, maior ou menor | Valor agendado em unidades mínimas, depois dia decrescente e nome |
| Texto livre | Título da despesa ou descrição da receita, sem espaços nas extremidades, com recurso ao nome quando vazio e depois dia decrescente |

A predefinição segue a descrição no menu. Na main o código ordenava também os pendentes por dia crescente. Nos empates em que a main não definia uma ordem total, a V2 usa o identificador estável no fim da comparação. O teste de domínio verificou as sete sequências em páginas de dois registos, com pagamento parcial, receitas, horas diferentes no mesmo dia e um filtro que seleciona a última linha. O teste de interface verificou a ordem efetiva por data, valor, texto livre e reposição da predefinição.

## Regressão e carga após corrigir a ordenação

O teste com 205 linhas devolveu 200 na primeira página e cinco na segunda, com 205 identificadores distintos. Verificou a prioridade de atrasados, hoje e flexíveis e repetiu a ordenação de linhas empatadas. A regressão passou com 86 testes de domínio e 16 de interface, quatro opcionais ignorados e zero falhas. Mantiveram-se os avisos do teclado decimal e da recolha de diagnósticos. Compilação Release no simulador e Debug para iPhone aprovadas, com assinatura verificada.

O perfil de carga opcional passou em separado. Cada volume teve sete repetições em SQLite isolado, com 100 movimentos no mês selecionado e 50 por página. A primeira coluna de tempos mede a preparação da ordem predefinida do mês. A segunda mede a leitura da primeira página com a ordem preparada. A verificação comparou os primeiros 50 identificadores com os da página. Os valores representam mediana / p95 em milissegundos.

| Transações na base | Ordenar o mês | Ler a primeira página |
|---:|---:|---:|
| 1.000 | 2,21 / 2,23 | 1,76 / 1,83 |
| 10.000 | 2,12 / 2,15 | 1,70 / 1,73 |
| 50.000 | 2,04 / 2,13 | 1,68 / 1,72 |
| 100.000 | 2,00 / 2,02 | 1,64 / 1,67 |
| 500.000 | 1,99 / 2,02 | 1,64 / 1,67 |

A preparação da ordem depende do número de movimentos do mês. A amostra não mede um mês com 500.000 movimentos. A ordenação faz uma leitura limitada aos campos necessários do mês e guarda os identificadores. As páginas seguintes reutilizam a sequência.

## Edição de séries com mês explícito — 12 de dezembro de 2026

Na main, o formulário guardava o mês da recorrência separadamente. Na V2, a data inicial determina o mês. O formulário passou a enviar essa data na criação e na edição e a reabrir despesas sem dia como flexíveis. Para séries trimestrais e semestrais, o mês escolhido é a primeira ocorrência da nova sequência. Uma alteração apenas do dia mantém o ciclo. O limite de edição continua a proteger o histórico.

No simulador de iPhone, dois testes de interface editaram séries anual e semestral de 1 de dezembro, selecionaram fevereiro e dia flexível, guardaram e reabriram o editor com os novos valores. A bateria de domínio V2 passou com 88 testes executados e dois testes de carga opcionais ignorados. Cobertura adicional de remoção da previsão antiga, totais dos dois meses, restauro V2, intervalos de 3, 6 e 12 meses, geração repetida, saldo e pagamento preservado. A primeira execução comparou agosto em UTC com o início do mês local. A asserção corrigida usa a meia-noite local, incluindo o horário de verão. Debug para dispositivo compilado com assinatura verificada. Sem instalação no iPhone físico.

## Conta Corrente, pagamentos e transferências — 13 de dezembro de 2026

Validação V2 com bases isoladas e simulador de iPhone. Passaram 88 testes de domínio e 21 de interface, sem falhas. Dois testes de interface de ordenação correram em separado (fourorder1) e os restantes na execução fourrest. Foram excluídos os quatro testes opcionais de carga e deslocação. Compilaram Release para simulador e Debug para dispositivo, com a assinatura Debug verificada por codesign. Não foi feita instalação no equipamento físico.

- As sete opções de ordenação e a reposição da predefinição foram exercitadas no menu, comparando a posição vertical de despesas pendentes de hoje e em atraso e depois de despesas pagas. A ordenação por estado usa a data agendada. O teste misto de domínio inclui pagamentos parciais, receitas e empates.
- A secção flexível começou recolhida, abriu, voltou a fechar e permitiu pagar. O restante de 100 passou a 80 ao escrever 20, voltou a 100 ao limpar e chegou a zero ao escrever 100. Após guardar 20 e reabrir, o restante era 80 e passou a 65 ao escrever 15.
- Em Mover dinheiro, Cancelar e Guardar ficaram visíveis. Guardar e Confirmar com valor vazio apresentaram o mesmo aviso temporário. Confirmar com 20 fechou o editor. O teste de serviço verificou os dois movimentos e a repetição idempotente.
- O Xcode emitiu avisos de dimensão inválida ao focar campos numéricos e um erro de localização de simctl na recolha de diagnósticos. A execução terminou com TEST SUCCEEDED e código 0. Não foi possível identificar a origem dos avisos de dimensão.

## Revisão da ordenação por proximidade — 13 de dezembro de 2026

Esta revisão substitui a ordenação cronológica dos pendentes descrita acima. No teste com referência no dia 11, as secções Hoje e Em atraso ficam no topo para os sete critérios. A predefinição apresenta os vencimentos futuros de 13 e 30 por esta ordem, seguidos dos pagamentos de 2 e 7. A opção Data mais antiga primeiro apresenta o dia 30 antes do 13. O teste com 205 movimentos verificou a prioridade antes de paginar.

Na execução near1 passaram 89 testes de domínio V2 e três testes de interface no simulador de iPhone, com dois testes opcionais de carga ignorados. Os testes de interface verificaram as sete escolhas e a reposição da predefinição com movimentos de hoje e em atraso, pagos e futuros. Release para simulador e Debug para dispositivo compilados, com assinatura Debug verificada.

## Novas recorrências e simulação anual — 13 de dezembro de 2026

A simulação V2 segue o cálculo da main para o ano hipotético. Considera os planos ativos que continuam no próximo mês, mesmo quando a primeira data real é futura. Ignora pagamentos e movimentos avulsos. Não grava ocorrências. Na Conta Corrente, uma série nova com dia definido começa na primeira data válida igual ou posterior a hoje. As séries existentes mantêm o histórico.

- Em 13 de dezembro de 2026, uma receita mensal de dia 1 começa em janeiro de 2027 e uma despesa anual de 1 de dezembro começa em dezembro de 2027. A validação em memória confirmou a ausência de efeitos retroativos na conta. O teste de interface criou um salário de 765 para dia 1, confirmou o saldo inalterado e verificou janeiro em Insights.
- Testadas as cinco frequências, a passagem do orçamento de dezembro para janeiro, a exclusão de planos inativos e expirados e os pagamentos por crédito associado. Nos três botões de informação, janeiro apresentou receitas de 950, despesas de 150 e remanescente de 800. Verificados 2 400 de reforço anual a 25%, 1 800 de amortizações recorrentes e 2 400 de amortização adicional.
- Capturas do simulador de iPhone em português e inglês mostram o montante restante completo na segunda linha. A captura portuguesa também mostra truncagem no subtítulo da categoria e no título do cartão de orçamento, fora do estado «Ainda pode gastar».
- Passaram 91 testes de domínio e três de interface específicos, sem falhas, nas execuções hypo5 e hypo6. Dois testes opcionais de carga ignorados. Release para simulador e Debug para dispositivo compilados, assinatura verificada. Persistem os avisos ao focar o teclado decimal e ao localizar simctl na recolha de diagnósticos. O Xcode terminou com código 0.

## Análise Mês e Ano e configuração dos meses

Passaram 92 testes de domínio V2 e três de interface no simulador de iPhone (types2 e typesPT). Dois testes opcionais de carga ficaram fora da execução. A agregação cobriu títulos em português e inglês, pagamentos parciais, categorias sem tipo, exclusões, cancelamentos e atualização após alteração de valor pago.

No simulador, três subscrições com descrições distintas somaram 30, dos quais 15 pagos e 15 por pagar. As três descrições apareceram no detalhe. A navegação anual passou de 2026 para 2024 e regressou a 2026, com totais de 30, 10 e 30. Confirmados o ícone das subscrições, a localização portuguesa do botão «Configurar Meses considerados», a abertura e o fecho da seleção e o recálculo do reforço ao excluir janeiro e voltar a incluí-lo.

## Pagamentos parciais, compras a crédito e subscrições — 13 de dezembro de 2026

Nas execuções paydate e paydate2 passaram 93 testes de domínio V2 e três testes da interface no simulador de iPhone. Os dois testes opcionais de carga ficaram de fora. A primeira verificação da data na interface procurava a formatação portuguesa do executor. Após alinhar a asserção com o idioma en_US da aplicação de teste, confirmou «Dec 13, 2026» ao reabrir uma despesa flexível prevista para dia 1, com 20 pagos e 80 em falta. No domínio, os dias 13 e 20 ficaram no histórico, no extrato e na auditoria, sem duplicar o segundo pagamento ao repetir a operação.

A compra a crédito de 35 e a despesa corrente de 5 apareceram no mesmo grupo. Dos 40 amortizados no mês seguinte, só 5 acresceram ao gasto. Verificados também edição, eliminação, restauro V2 e saldo bancário. Os filtros de subscrições mostraram a mensal por pagar e, em «Todos», também a anual, excluindo uma despesa de outro tipo com «subscription» na descrição.

Compilações Debug para dispositivo e Release para simulador concluídas, assinatura verificada com codesign. Aviso de simctl na recolha de diagnósticos. Sem instalação em equipamento físico.

## Histórico e evolução temporal — 13 de dezembro de 2026

A leitura da main e da branch de trabalho mostrou que Análises usava eventos de auditoria. Uma edição ou um valor planeado podia aparecer como movimento. A V2 também apresentava ações não reconhecidas como «Conta alterada». O novo histórico consulta os lançamentos em vigor. Mantém o total em valor absoluto, incluindo transferências uma vez. O teste com datas iguais e duas páginas distingue um pagamento, uma transferência, um depósito independente e um levantamento a crédito. O total passa de 9 para 6 ao eliminar o movimento de crédito de 3. A auditoria permanece intacta. A validação usa dados sintéticos e não identifica movimentos individuais do equipamento do utilizador.

O gráfico usava limites diferentes para a linha e o eixo. Os saldos dos ativos eram lidos à meia-noite, antes dos movimentos desse dia. A regressão verifica uma parcela de 20 registada às 18 horas, 80 por realizar numa poupança e uma dívida que passa de 80 para 40 na previsão. No simulador, o teste do saldo verifica 300 na data atual e a mudança da data ao tocar noutro ponto. Os testes de interface cobrem o menu, a opção de fecho ao pagar, um único movimento após um pagamento, os dois atalhos para simulações e a configuração de meses.

Passaram 95 testes de domínio V2 e sete testes distintos de interface no simulador de iPhone, nas execuções ana1 a ana6, contando os resultados após as correções. Dois testes opcionais de carga ficaram de fora. As repetições corrigiram uma consulta de contagem do XCTest e a sincronização com o fecho do menu e da secção de ações rápidas. A execução ana6 passou os três testes finais de seleção no gráfico, atalho em português e pagamento com consulta do histórico. Capturas revistas em português na Visão Geral e em inglês na evolução. Debug para dispositivo e Release para simulador compilados, assinatura de dispositivo válida. Persistiu o aviso de simctl na recolha de diagnósticos. Sem instalação no iPhone físico.

## Regresso da seleção horizontal, orçamento e navegação — 13 de dezembro de 2026

A comparação com a main (81acf34, AccountsViews.swift e MoneyComponents.swift) confirmou a seleção de duas contas por listas horizontais, a inversão por botão, a proteção do saldo da origem e o aviso sobre receitas reservadas. A V2 mantém Cancelar e Guardar e os avisos temporários. Na captura em português, a receita de 150 € para janeiro de 2027 aparece em dezembro de 2026 com «Apenas no orçamento do mês seguinte». A segunda receita de 150 € fica sem esse aviso. O saldo apresentado é 300 € e o disponível no mês é 150 €.

Os testes de transferência verificaram uma operação de 7,50 entre contas com 20 e 5. Ambas ficaram com 12,50. Repetir a operação e tentar transferir mais 12,51 preservou os dois movimentos bancários, um evento de auditoria e uma única linha em Análises. O extrato distingue entrada e saída.

Na primeira passagem por iOS 26.5, a barra do teclado tapava os botões por baixo do campo numérico. A edição de uma receita, a limpeza e a confirmação de uma parcela falharam. A aplicação passou a deslocar o campo e as ações para a área visível ao abrir o teclado. A regressão rev26-final no iPhone 17 com iOS 26.5 passou os oito percursos selecionados, incluindo os quatro atalhos de Análises para os detalhes de Gestão, as duas listas em Mover dinheiro, o aviso de orçamento, a ordenação, a edição de receita, as subscrições e os pagamentos. Cada atalho foi testado com dois ativos do mesmo tipo. Ao fechar o detalhe ficou selecionada a tab Gestão e visível a linha do ativo.

No teste de fecho com falha injetada, o simulador avisou que a limpeza da base temporária coincidia com o fecho assíncrono do SQLite. Essa base única fica agora a cargo da limpeza de temporários do simulador. A repetição rev26-store2 passou 100 testes de domínio sem esse aviso. Dois testes opcionais de carga ficaram fora desta execução. Debug para dispositivo e Release para simulador passaram. A assinatura foi verificada com codesign. Não houve instalação em equipamento físico.

A execução app-review27 de MoneyControl Full Tests no simulador de iPhone 18 Pro com iOS 27 terminou com TEST SUCCEEDED. Dos 102 testes de domínio contabilizados, 100 passaram e dois opcionais foram ignorados. Das 34 execuções de interface, 32 passaram, incluindo quatro configurações de lançamento, e duas opcionais foram ignoradas. Zero falhas. Os quatro casos opcionais são de carga e desempenho com bases preenchidas. Não se repetiram essas medições nesta revisão. O Xcode ainda emitiu avisos de dimensão ao focar o teclado e uma falha ao localizar simctl na recolha de diagnósticos. Não foi possível atribuir os avisos de dimensão a uma linha de código. Este resultado não prova ausência de erros fora dos cenários testados.
