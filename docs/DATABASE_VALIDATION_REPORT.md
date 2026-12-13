# Validação da base de dados SpendWise

## Âmbito e estado

Validação em 10 de dezembro de 2026 na branch local `refactor/incremental-performance`. A referência de código e interface é a `main` em `81acf34`. O pedido restringiu a execução à aplicação V2. A leitura de ficheiros antigos foi exercitada exclusivamente através do restauro da V2. Todos os dados dos ensaios são fictícios.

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
