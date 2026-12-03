# Adota Fácil — refatoração e dashboard

Branch: `feature/refatoracao-dashboard`. Nenhum merge ou deploy faz parte desta etapa.

## Arquitetura

Flutter / Dart + Provider → controllers → repositories e services → Firebase.
O dashboard e os controles administrativos utilizam a API REST própria em
`functions/`, com Firebase Cloud Functions (Node.js 22, JavaScript), Firebase Admin SDK,
Firestore e Firebase Authentication. A API valida o ID token e a claim `admin`.
O WhatsApp consulta apenas o contato do anunciante de um animal disponível.

## Execução e testes

Na raiz do repositório, execute:

```bash
flutter pub get
flutter analyze
flutter test
cd functions
npm install
npm test
```

O primeiro npm install gera package-lock.json; versionar o lockfile após validar a resolução.
Para testar as regras, utilize os emuladores do Firebase com o projeto fictício:

```bash
cd ..
functions/node_modules/.bin/firebase emulators:exec --project demo-adota-facil --config firebase.json --only auth,firestore,storage "npm --prefix functions run test:rules"
```

Em Windows, use `npx --prefix functions firebase-tools` ou a CLI Firebase instalada.
O workflow `validacao-refatoracao.yml` testa apenas a branch de trabalho e não realiza deploy.

## API e acesso administrativo

O Swagger está disponível em `/docs` e a especificação em `/openapi.json`.
Rotas públicas de documentação e health não contêm informações privadas.
Os endpoints do dashboard e gestão exigem token Firebase com Custom Claim `admin: true`.
Somente o endpoint autenticado de contato aceita usuários comuns.

Para um ambiente de teste previamente autorizado, um operador com Application Default Credentials
pode conceder a claim mediante o script `functions/scripts/admin.js`:

```bash
cd functions
node scripts/admin.js ID_DO_PROJETO_DE_TESTE UID_DO_ADMIN grant
```

Use `revoke` para revogar. Faça novo login após a alteração.
Não disponibilize o script nem credenciais no cliente Flutter.
Não atribua privilégios a partir de campos editáveis do perfil.

Configure o endereço da função publicada no ambiente de teste:

```bash
flutter run --dart-define=ADOTA_API_URL=https://REGIAO-PROJETO.cloudfunctions.net/api
```

Em emulador Android, use a URL HTTP local do Functions Emulator com host 10.0.2.2
e o projeto Firebase de teste. Para navegador ou desktop, localhost.
Configure Auth, Firestore e Storage do ambiente de teste antes de executar;
não aponte testes de integração para produção.

## Indicadores e dados

O dashboard soma anúncios ativos e arquivados; não conta os arquivados sem adoção como disponíveis.
A data de adoção é registrada somente quando uma adoção é marcada. Registros antigos sem data são
identificados separadamente. Reabrir uma adoção remove a data atual. O gatilho registrarHistoricoAdocao registra cada transição futura, sem identificadores pessoais; não há reconstrução retroativa. Os totais de animais filtrados por período usam data de cadastro;
a série mensal usa a data de cada cadastro/adoção. Usuários e solicitações são globais.
O filtro de espécie normaliza cão/cachorro/gato; localização usa o campo textual existente.

O catálogo carrega lotes de 25 anúncios. A pesquisa independente percorre até quatro lotes por ação, com normalização de acentos e filtros, e permite continuar até esgotar os resultados. Ainda não usa índice textual dedicado.
As consultas do dashboard projetam somente campos necessários, mas ainda percorrem os registros
para calcular históricos; agregações materializadas serão úteis quando a base crescer.

## Imagens, notificações e exclusão

Novos anúncios e alterações de fotos usam Storage com caminhos por proprietário.
Fotos legadas em Base64 permanecem legíveis, e imagens existentes não foram migradas em massa.
O cadastro inicial também envia novas fotos ao Storage. O script de migração abaixo começa em modo somente leitura e exige confirmação explícita para gravar. Registros mistos e arquivados exigem revisão manual.
Notificações de novos anúncios usam FCM com adesão opcional no Android/iOS. É necessário validar
permissões e configuração APNs no iOS, e permissão de notificações no Android. Não há suporte push web nesta etapa.
A exclusão autentica novamente o usuário antes de remover a conta; a limpeza subsequente depende
da Cloud Function de exclusão instalada e deve ser validada em ambiente de teste.
As regras novas e os gatilhos não devem ser publicados antes de validar a versão atualizada do app.
O Storage usa consultas de autorização ao Firestore; confira o IAM exigido na implantação.

## Implantação futura (somente após aprovação)

Cloud Functions exige plano Blaze para publicação. Preparar um projeto separado,
executar emuladores, testar o app e a API, conferir regras, claims e notificações.
Nenhuma chave de serviço, função, regra, claim ou dado real foi alterado em produção.
Antes de solicitar merge, verificar o resultado dos workflows, resolver dependências e revisar
os cenários de cadastro, edição, adoção, arquivamento, exclusão, moderação e exportação em dispositivos.

## Migração de imagens existentes

Faça backup antes de qualquer aplicação e teste em projeto separado. Com credenciais ADC autorizadas, na pasta functions:

```bash
node scripts/migrar-fotos.js PROJETO BUCKET
```

O comando acima apenas simula. Após revisar o resultado e obter autorização para o ambiente, use `--apply --confirm=PROJETO`. O script não sobrescreve alterações concorrentes. Não foi executado contra produção.
