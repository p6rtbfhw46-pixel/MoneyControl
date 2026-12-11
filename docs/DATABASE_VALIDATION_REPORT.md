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

## Cobertura em aberto

A paridade visual integral requer evidência comparável para iPhone e iPad, incluindo estados preenchidos. Os ensaios de repositório não medem frames perdidos durante o scroll, nem o arranque da aplicação com cada volume carregado. A V2 mantém tipos antigos em adaptadores de apresentação. A verificação de produção continua aberta.
