# Adota Fácil — refatoração e dashboard

Branch: `feature/refatoracao-dashboard`. A API Python está publicada no Render para homologação. Nenhuma publicação de regras Firebase ou merge na main faz parte desta rodada.

## Arquitetura

Flutter / Dart + Provider → controllers → repositories e services → Firebase.
O APK de homologação usa a API REST Python/FastAPI em `api_python/`, hospedada no Render, com Firebase Admin SDK, Firestore e Firebase Authentication. A API Node.js em `functions/` é mantida para compatibilidade e testes de regras. A API valida o ID token, o bloqueio do perfil e a claim `admin` para rotas administrativas. Os controllers de autenticação e catálogo recebem interfaces de repositório. Alguns controllers e serviços ainda usam os SDKs Firebase diretamente, como a leitura das avaliações no perfil do pet.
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
functions/node_modules/.bin/firebase emulators:exec --project demo-adota-facil --config firebase.json --only auth,firestore,storage,functions "npm --prefix functions run test:rules"
```

Em Windows, execute a partir da raiz com `npx --prefix functions firebase-tools emulators:exec --project demo-adota-facil --config firebase.json --only auth,firestore,storage,functions "npm --prefix functions run test:rules"`.
O workflow `validacao-refatoracao.yml` valida a branch de trabalho e a main, sem deploy e sem gerar APK. Por decisão da equipe, qualquer nova compilação de APK fica para depois do merge aprovado na main.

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

### APK de teste no emulador Android

Use Node.js 22, JDK 21 para a suíte de emuladores e uma versão do Flutter compatível com o `pubspec.yaml`. Abra um emulador Android no Android Studio e inicie o Firebase local na raiz do repositório.

```bash
npm --prefix functions install --ignore-scripts
npx --prefix functions firebase-tools emulators:start --project demo-adota-facil --config firebase.json --only auth,firestore,storage,functions
```

Os artefatos históricos `adota-facil-apk-debug` das execuções anteriores podem ser usados enquanto estiverem disponíveis. Nenhum novo APK é produzido pelo CI durante esta revisão. Instale o APK extraído no emulador Android. O app de CI usa o projeto fictício `demo-adota-facil` e o endereço `10.0.2.2` para acessar Auth (9099), Firestore (8080) e a API Python (8000) na máquina do emulador; Storage e Functions são usados nos testes legados. Use contas e dados sintéticos. O APK requer o emulador Android. A entrega de push e o login com Google exigem validação em um ambiente Firebase de homologação autorizado.

Somente após a integração aprovada na main, em uma cópia isolada do repositório, para gerar o APK de emulador localmente:

```bash
cp functions/test-fixtures/google-services.demo.json android/app/src/debug/google-services.json
flutter build apk --debug --dart-define=ADOTA_EMULADORES=true --dart-define=ADOTA_API_PYTHON=true
```

Em PowerShell, substitua `cp` por `Copy-Item`. Use a configuração de demonstração apenas nessa cópia. A análise estática e os testes de widget rodam no CI, sem compilação de APK. A integração faz chamadas HTTP à API emulada, testa a autenticação e executa uma simulação da migração com uma foto sintética.

## Modelo de dados e privacidade

| Coleção | Finalidade e acesso |
| --- | --- |
| `usuarios` | Perfil privado, com leitura e edição pelo titular dentro das regras. Funções administrativas retornam campos selecionados. |
| `animais` | Anúncios públicos incluindo os dados publicados no anúncio. O proprietário controla criação, edição e adoção. |
| `animaisArquivados` e `historicoAdocoes` | Arquivos e transições usados na moderação e nos indicadores. O histórico de transições usa espécie, ação e data. |
| `solicitacoesAdocao` | Documentos das partes envolvidas. O repositório existe, e a integração da jornada completa com a interface precisa ser verificada. |
| `avaliacoes`, `denuncias` e `auditoriaAdmin` | Avaliações públicas. Denúncias e auditoria administrativas. |

O telefone é entregue pelo endpoint autenticado de contato para um anúncio disponível. O perfil privado não é lido por terceiros no Firestore. Antes de publicar, revise a exposição do nome e do contato e informe ao anunciante quais dados serão divulgados. Defina finalidade, base legal e prazo de retenção para perfis, avaliações, denúncias, logs e backups. Valide a resposta a solicitações de titulares e a conclusão da limpeza após exclusão em homologação. Consulte o [guia da ANPD](https://www.gov.br/anpd/pt-br/centrais-de-conteudo/materiais-educativos-e-publicacoes).

## Indicadores e dados

O dashboard soma anúncios ativos e arquivados; não conta os arquivados sem adoção como disponíveis.
A data de adoção é registrada somente quando uma adoção é marcada. Registros antigos sem data são
identificados separadamente. Reabrir uma adoção remove a data atual. A API e o gatilho legado registram as transições dos respectivos fluxos. O gatilho ignora as transições que a API já gravou na mesma transação. O histórico não inclui identificadores pessoais nem reconstrói transições antigas. Os totais de animais filtrados por período usam data de cadastro;
a série mensal usa a data de cada cadastro/adoção. Usuários e solicitações são globais.
O filtro de espécie normaliza cão/cachorro/gato; localização usa o campo textual existente.

O catálogo carrega lotes de 25 anúncios. A pesquisa independente percorre até quatro lotes por ação, com normalização de acentos e filtros, e permite continuar até esgotar os resultados. Ainda não usa índice textual dedicado.
As consultas do dashboard projetam somente campos necessários, mas ainda percorrem os registros
para calcular históricos; agregações materializadas serão úteis quando a base crescer.

## Imagens, notificações e exclusão

Com ADOTA_API_PYTHON=true, novos anúncios e alterações de fotos usam a API Python e Cloudinary com identificadores de mídia por proprietário. O caminho legado usa Firebase Storage, indisponível no plano atual. Fotos legadas em Base64 permanecem legíveis. A migração Cloudinary é documentada em api_python/README.md, exige backup protegido e conferência de cada foto; registros mistos, arquivados e perfis exigem revisão. As fotos novas de perfil usam o campo privado do documento do titular no Firestore, com limite de 600 KiB antes de codificar em Base64. A substituição atualiza os campos de foto em uma única operação. As fotos legadas em Base64 permanecem onde estão. A estação administrativa de migração opera separadamente da API em modo somente leitura.
Notificações de novos anúncios usam FCM com adesão opcional. O Android declara POST_NOTIFICATIONS e o iOS declara os recursos Push e Background Modes. O provisionamento Apple, a credencial APNs no Firebase e o recebimento em aparelhos exigem homologação. O gatilho legado atualizado ignora anúncios encaminhados pela API Python.
A exclusão autentica novamente o usuário antes de remover a conta. A Cloud Function remove os dados vinculados, preserva estatísticas sem o dono original e diferencia caminhos atuais e legados das imagens. Valide o gatilho na homologação e monitore falhas de limpeza.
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

O comando acima é legado, apenas simula a migração para Firebase Storage. Não executar no projeto atual, que não dispõe de bucket ativo. Para Cloudinary, consultar api_python/README.md. Não houve migração real nesta rodada.

## Backup, restauração e implantação

1. Antes de uma implantação autorizada, confirme o projeto, a região, o plano, o bucket, o SHA revisado e os acessos de leitura e implantação. Registre quem aprova, executa e verifica.
2. Trate Firestore, Authentication e Storage como conjuntos de backup separados. Para Firestore, avalie backups agendados ou exportação gerenciada e confirme plano e custo. Para Auth, planeje uma exportação protegida e confirme quais provedores, hashes de senha e claims precisam de validação na restauração. Para Storage, planeje a cópia dos objetos, nomes, tipos, metadados e referências de imagens.
3. Restrinja o acesso ao material de backup, registre retenção e descarte, e armazene o código, regras, índices, configuração de implantação e inventário de funções versionados. Use o gerenciador de segredos para credenciais de serviço.
4. Restaure primeiro em um projeto de homologação autorizado. Compare contagens e amostras, valide vínculos entre usuários e animais, abra fotos de teste, revise claims e regras e verifique a API e os fluxos de acesso.
5. Confirme o ponto de recuperação disponível e o tempo de recuperação medido. Para reverter código ou regras, tenha o SHA anterior e a configuração correspondente. A recuperação de dados exige avaliação e autorização específicas para preservar alterações posteriores ao ponto restaurado.

Referências oficiais: [backups do Firestore](https://firebase.google.com/docs/firestore/backups),
[exportação de usuários](https://firebase.google.com/docs/cli/auth),
[emuladores](https://firebase.google.com/docs/emulator-suite),
[preços](https://firebase.google.com/pricing).


## Homologação Android e entrega

O workflow `validacao-refatoracao.yml` não gera mais artefatos APK automaticamente. Para o aparelho físico, use o último artefato histórico `adota-facil-apk-homologacao`, enquanto disponível; o APK de emulador não é conectado ao projeto real. A nova compilação, incluindo a versão assinada, deve ser solicitada somente após a aprovação e o merge na main. A homologação usa
`https://adota-facil-api-homologacao.onrender.com`. O script PowerShell
verifica a origem HTTPS, o projeto Firebase e as rotas /health e /animais antes de compilar.

A opção Esqueci minha senha usa Firebase Authentication e não exige a senha antiga.
O resultado exibido não confirma a existência de uma conta. Confira entrega real
do e-mail, link de redefinição, acesso com a nova senha e rejeição da senha antiga.
Os testes usam endereços fictícios, mocks e o emulador de Auth.

### Critérios antes da entrega

| Cenário | Evidência necessária |
| --- | --- |
| Layout | Testes de largura, escala de fonte e inset Android; conferência visual em aparelho físico. |
| Autenticação | Cadastro, login, logout, recuperação e alteração de senha; entrega real do e-mail em conta controlada. |
| Perfil e favoritos | Edição pelo titular e rejeição de acesso de terceiros. |
| Catálogo | Cadastro, edição, arquivamento, adoção, reabertura, pesquisa e filtros. |
| Fotos | Upload, rejeição de dados inválidos, exclusão e isolamento; integração Cloudinary com conta de teste. |
| Administração | Claim admin, rejeição de token ausente, usuário comum ou bloqueado, indicadores e moderação. |
| Push | Teste com destinatário controlado; evitar envio em massa ou duplicação pelo gatilho antigo. |
| Exclusão | Reautenticação, bloqueio durante limpeza, remoção de mídia e dados vinculados, anonimização e verificação de objetos legados. |
| Entrega | CI aprovado no SHA entregue, APK físico validado, assinatura de produção e revisão pela equipe. |

O modo ADOTA_SOMENTE_LEITURA impede mutações na API Python, mas não impede
cadastros em Firebase Authentication nem as operações de perfil, favoritos e outras
escritas diretas permitidas pelas regras Firestore. Não use dados de terceiros
para testar alterações. Testes de escrita exigem um projeto de teste separado ou
uma conta e dados sintéticos explicitamente autorizados. A publicação de regras
e o corte dos clientes legados devem ser coordenados com a equipe.

Configure CLOUDINARY_URL exclusivamente no ambiente seguro do Render.
Não exponha chaves em arquivos versionados. Antes de liberar escrita, teste
upload e exclusão no Cloudinary de homologação e confira o plano, a política de
retenção e a limpeza de objetos antigos. Mantenha ADOTA_FCM=0 até validar o
fluxo com um destinatário de teste, sem disparo para inscritos reais.

### Assinatura Android

A compilação debug não é uma versão de produção. A configuração Gradle usa uma
chave de release apenas se as quatro variáveis abaixo estiverem presentes:

- ADOTA_ANDROID_KEYSTORE: caminho absoluto para o arquivo de chave.
- ADOTA_ANDROID_STORE_PASSWORD: senha do armazenamento.
- ADOTA_ANDROID_KEY_ALIAS: alias da chave.
- ADOTA_ANDROID_KEY_PASSWORD: senha da chave.

Use a chave controlada pela equipe e mantenha cópia protegida. Sem essas
variáveis o build release não recebe assinatura de produção. Após validar o
ambiente, execute flutter build apk --release com ADOTA_API_PYTHON=true e a
origem HTTPS aprovada em ADOTA_API_URL (por --dart-define). Verifique a
assinatura com apksigner verify --verbose --print-certs e registre o SHA-256 do
APK. Não distribua uma versão unsigned ou assinada com chave debug como final.
Um APK de produção com certificado diferente não atualiza diretamente um
APK debug instalado. Preserve dados locais antes de desinstalar.


### Validação sem APK e dependências

O CI mantém a análise Flutter, os testes Dart, Python, Node.js e as regras
Firebase com dados fictícios. A auditoria npm de produção deve passar no nível
moderado e a auditoria completa não permite achados altos ou críticos.
A auditoria Python usa pip-audit nos requisitos de produção. Os overrides do
Firebase CLI são limitados à árvore de desenvolvimento e devem ser validados
com os emuladores antes da entrega; não usar npm audit fix --force sem revisar
os efeitos de uma mudança incompatível.

A API de homologação no Render continua com escrita desabilitada e FCM desligado.
A atualização dessa API não libera as escritas diretas dos clientes Firebase
nem autoriza alterações nas regras de produção. Antes da entrega, confirme as
credenciais Cloudinary em ambiente de teste, a assinatura de produção e os
fluxos de aparelho físico com uma conta de teste, incluindo o e-mail real.


## Revisão técnica antes do merge

Validação anterior no commit 081d5672412040fe2cef6d31314153bef6927f1c:
93 testes aprovados (49 Flutter, 20 Python unitários, 2 integração Python,
11 Node unitários e 11 integração Firebase). Auditorias npm e pip-audit
sem vulnerabilidades conhecidas. Diagnóstico Cloudinary real: autenticação,
upload de imagem sintética, comparação byte a byte e exclusão aprovados.
Inventário sem escrita: 16 anúncios, 13 elegíveis, 18 fotos elegíveis
(1.186.188 bytes), 3 anúncios para revisão; 13 perfis, 3 com Base64.
Não interpretar esses dados como confirmação de migração.

A revisão preserva importações Flutter Material e nomes legados nesta rodada
para evitar mudança de SDK e renomeações que afetem outros integrantes.
Os avisos informativos de depreciação não são erros de compilação.
Não suprimir diagnósticos apenas para obter uma contagem zero.

Critérios externos ainda necessários: backup permanente e execução
administrativa da migração; validação dos casos não elegíveis; teste de
e-mail real e push somente em conta/dispositivo de teste; homologação
visual no aparelho; aprovação da equipe. Não gerar APK antes do merge.

## Sequência de implantação e reversão

1. Fixe o SHA aprovado e registre os SHAs do código, do deploy Render e das
   regras em execução. Teste a restauração do backup de fotos em um ambiente
   descartável e guarde a segunda cópia cifrada.
2. Pela revisão da equipe, confirme se o gatilho legado existe. Se existir,
   atualize o gatilho para que anúncios da API gerem uma única notificação
   antes de habilitar o FCM da API. Valide com um destinatário sintético.
3. Coordene a aplicação das regras com o cliente atualizado e o endpoint de
   fotos que exige anúncio. Confira permissões, edições e exclusão de conta
   com dados sintéticos. Mantenha a API pública somente leitura até a aprovação.
4. Após o merge autorizado, valide Android e iOS com conta controlada.
   Confira assinatura, Google, e-mails reais de recuperação e de mudança de
   endereço, opt-in de push, primeiro e segundo plano e diferentes tamanhos de tela.
5. Para reverter código, retorne ao deploy Render e às regras versionadas
   anteriores e desative o FCM da API durante a transição. Verifique os clientes
   ativos antes de reabrir escritas. Para reverter fotos, use o procedimento
   transacional do [runbook da API](../../api_python/README.md#reversão-da-migração).

### Diagnóstico de propriedade

A elegibilidade exige UID válido, perfil disponível e conta correspondente
no Firebase Authentication. Para cada caso inválido, compare a referência
do anúncio com registros originais autorizados, históricos de mudança de
identidade e dados de autoria contemporâneos ao cadastro. Nome, telefone,
semelhança da foto e disponibilidade do usuário são insuficientes para
atribuir titularidade. Registre a evidência individual e mantenha o vínculo
original enquanto ela não for conclusiva.


## Acabamento e desempenho

A branch de acabamento acrescenta cache persistente de até 25 anúncios por
categoria conhecida, com validade de 24 horas e escopo por URL da API.
O cache não guarda Base64, nome de anunciante, tokens ou fotos de perfil.
As fotos públicas de animais no Cloudinary podem usar cache em disco
limitado a 100 objetos, com período de descarte de um dia de inatividade.
Dados locais são provisórios: durante a atualização ou em caso de falha,
a interface informa que a disponibilidade pode ter mudado. A consulta
autorizada do servidor continua sendo a fonte de verdade.
O primeiro acesso sem cache ainda depende do tempo de inicialização do
Render gratuito. A consulta inicia junto da montagem dos providers,
sem ping recorrente nem serviço pago. A tela inicial permite atualização
por gesto, mostra skeleton durante a primeira leitura e mantém os cards
durante a atualização. Não confundir isso com tarefas executadas enquanto
o aplicativo está fechado.

O Android reutiliza a logo original assets/image/Parceiros.png nos recursos
do launcher e da tela de abertura; o nome exibido é Adota Fácil. A aparência
deve ser conferida em Android 12+ e aparelhos anteriores. O iOS teve o nome
ajustado, mas sua distribuição e identidade visual completa exigem homologação.

Após aprovação da branch e homologação dos fluxos, a equipe pode executar
api_python/gerar_apk_release.ps1 a partir da estação Windows com uma chave
de produção previamente escolhida e preservada fora do repositório.
O script verifica projeto, API, assinatura e SHA-256. Não gera nova chave,
não armazena senhas e não publica o APK. Uma chave debug não serve para
distribuição definitiva; registre o certificado de produção e preserve a
chave para atualizações futuras.

Antes de liberar escrita: confirme e publique regras e índices revisados
no Firebase; confirme existência e versão de gatilhos antigos; use dados
sintéticos para testar permissões, login Google, e-mail e push em um
destinatário controlado. Alinhe a branch de implantação do Render à main
e mantenha deploy automático desligado até aprovar a transição.
A configuração ADOTA_SOMENTE_LEITURA permanece ativa e ADOTA_FCM desligado
até essa aprovação. Nenhum serviço pago é necessário para as etapas
de acabamento; não publicar Cloud Functions que exijam Blaze sem autorização.

A pesquisa também reutiliza a primeira página pública em cache e aplica os filtros localmente antes de obter os resultados reais. Os cards provisórios não permitem abrir detalhes ou editar anúncios até a resposta atual do servidor. Registros mistos com Base64 não têm suas URLs substituídas pelo cache; o app mantém a prioridade de imagem legada.
