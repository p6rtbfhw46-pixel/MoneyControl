# Instruções do repositório SpendWise

## Execução e âmbito

Este projeto é uma app SwiftUI/SwiftData. A branch de trabalho exclusiva é
`refactor/incremental-performance`; `main` e `refactor/database-v2` devem permanecer
intactas. A execução desta missão é autónoma e contínua: enquanto existirem
tarefas executáveis, analisar, implementar, compilar, testar, corrigir e
documentar sem pedir aprovação entre fases.

Não criar commits nem fazer push sem autorização explícita do utilizador.
Não fazer reset destrutivo, não apagar stores ou backups, não aceder a dados
pessoais reais e não publicar a aplicação.

## Fonte de verdade documental

Antes de alterar modelos ou fluxos financeiros, ler:

- `docs/DATABASE_ARCHITECTURE_V2.md` — decisões e limites da arquitetura;
- `docs/DATABASE_MIGRATION_PLAN.md` — sequência e critérios técnicos;
- `docs/DATABASE_MIGRATION_PROGRESS.md` — estado efetivamente validado;
- `docs/DATABASE_V2_UI_PARITY.md` — matriz de equivalência por funcionalidade.

Estes documentos devem descrever o código desta branch, distinguindo sempre:
trabalho existente apenas na branch experimental, componentes V2 transferidos,
integração efetiva nesta branch, validação executada e trabalho pendente.

## Arquitetura V2 e integridade

A aplicação final deve preservar a interface original do commit `81acf34` e
usar exclusivamente a persistência V2 no fluxo normal. A V2 calcula durante
alterações financeiras e consulta durante a apresentação; a conta corrente não
carrega o histórico completo. Dinheiro persistido usa `Int64` em unidades
mínimas, com conversões centralizadas e `Decimal` para cálculos intermédios.

Instalações novas criam diretamente o schema V2. Não existe migração automática
V1→V2 no arranque, nem entidades V1 como camada permanente de compatibilidade.
A conversão dos dados pessoais só ocorre posteriormente, sobre uma cópia/backup
validado, através de ferramenta ou target temporário isolado. O backup original
e a store V1 nunca são apagados ou alterados automaticamente.

Operações financeiras devem ser atómicas, idempotentes e reconciliáveis, com
`operationID`, efeitos identificáveis, saldos e resumos persistidos, referências
válidas, tombstones quando necessário e um único `save()` por unidade lógica.
Recorrências são materializadas de forma incremental e idempotente para o mês
atual e os 12 meses seguintes; a renderização nunca gera recorrências.

## Interface original obrigatória

`ContentView` e todos os componentes originais são a referência visual e
funcional. Não usar `SpendWiseV2RootView` como interface principal, não criar
ecrãs simplificados e não alterar identidade visual, navegação, layouts,
tipografia, assets, formulários, estados, gestos, traduções ou segurança salvo
quando a alteração for estritamente necessária para trocar a origem dos dados.

Integrar modelos, DTOs, repositórios, ViewModels e serviços V2 nos ecrãs
originais, preservando iPhone e iPad. Não declarar paridade visual sem evidência
comparável; documentar limitações quando screenshots ou execução não forem
possíveis.

## Xcode e validação

Usar as ferramentas do Xcode para adicionar ficheiros aos targets, nunca editar
diretamente `.pbxproj`. Usar `BuildProject`, testes Xcode e diagnósticos de
ficheiros; não assumir que uma compilação ou teste passou sem o executar.
Registar no progresso testes, benchmarks, migrações, limitações e evidência.

Preservar dados existentes e resolver falhas de migração sem apagar a base de
dados. CloudKit permanece fora do âmbito desta refatoração.
