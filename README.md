# Adota Fácil 🐾

**Projeto Integrador — Técnico em Desenvolvimento de Sistemas | SENAC**

O Adota Fácil é uma plataforma de adoção responsável de animais. Conecta pessoas interessadas em adotar a tutores, protetores independentes e instituições que divulgam animais disponíveis para adoção, reunindo catálogo, divulgação de anúncios, comunicação e gestão administrativa.

> O projeto facilita o contato entre adotantes e anunciantes. A guarda e os cuidados do animal são responsabilidade de seu tutor ou instituição, não da plataforma. A adoção é realizada entre as partes responsáveis.

A versão registrada no `pubspec.yaml` é **1.0.4+5** (versão do código mobile, não confirmação de APK publicado).

## Sumário

- [Objetivos e público-alvo](#objetivos-e-público-alvo)
- [Funcionalidades](#funcionalidades)
- [Tecnologias utilizadas](#tecnologias-utilizadas)
- [Arquitetura do sistema](#arquitetura-do-sistema)
- [Estrutura do repositório](#estrutura-do-repositório)
- [Instalação e execução](#instalação-e-execução)
- [API REST e Swagger](#api-rest-e-swagger)
- [Configuração e variáveis de ambiente](#configuração-e-variáveis-de-ambiente)
- [Como executar os testes](#como-executar-os-testes)
- [Segurança e privacidade](#segurança-e-privacidade)
- [Publicação e distribuição](#publicação-e-distribuição)
- [Contribuição e manutenção](#contribuição-e-manutenção)
- [Limitações e próximas etapas](#limitações-e-próximas-etapas)
- [Documentação técnica](#documentação-técnica)
- [Equipe e licença](#equipe-e-licença)

## Objetivos e público-alvo

- Facilitar a descoberta de animais disponíveis para adoção.
- Dar visibilidade aos anúncios de tutores, protetores e ONGs.
- Organizar o contato entre interessados e responsáveis pelos animais.
- Apoiar o controle de anúncios e a moderação por administradores.
- Proteger informações pessoais e reduzir o acesso indevido a dados.

**Público:** pessoas interessadas em adotar, anunciantes (incluindo tutores, protetores e instituições), e equipe administrativa. Instituições e protetores podem utilizar o cadastro comum de anunciante e publicar vários animais; não é necessária uma modalidade separada de cadastro institucional.

## Funcionalidades

As funcionalidades abaixo estão representadas no código. Sua disponibilidade em um ambiente publicado depende da versão implantada, das permissões, da configuração e da homologação.

| Perfil / módulo | Funcionalidades |
| --- | --- |
| Visitante | Catálogo de animais disponíveis, filtros, pesquisa, detalhes do animal, galeria de fotos e perfil público do anunciante. |
| Usuário | Cadastro, login por e-mail/senha e Google, recuperação de senha, edição de perfil, favoritos e contato com anunciantes. |
| Adotante e tutor | Conversas privadas, avaliações e denúncias; acesso de acordo com a identidade e as permissões. |
| Anunciante | Cadastro e edição de animais, upload de fotos, gerenciamento dos próprios anúncios, registro de adoção, reabertura quando aplicável e arquivamento. |
| Administração | Dashboard, indicadores, filtros, gestão e moderação de usuários e animais, registros de adotados/arquivados, denúncias, auditoria e cadastro/edição assistidos. |
| Notificações | Divulgação de novos anúncios via Firebase Cloud Messaging, quando habilitada. |
| Portal web | Páginas públicas, área de conta, favoritos, anúncios, mensagens e administração. |
| Relatórios | Indicadores e relatórios administrativos; exportação PDF no Flutter e CSV/impressão no portal, conforme cada implementação. |

Um animal adotado deixa de aparecer no catálogo público. Seu anúncio e histórico continuam acessíveis ao titular e nas áreas administrativas autorizadas. **Meus anúncios** é uma área de gerenciamento do tutor, não uma seção de apadrinhamento nem um registro de animais sob guarda da plataforma.

## Tecnologias utilizadas

| Camada | Tecnologia / responsabilidade |
| --- | --- |
| Aplicativo | Flutter, Dart (SDK `^3.12.1`), Material Design, Provider e ChangeNotifier. |
| Portal web | Next.js 16.5.1 (App Router), React 19.3.1, TypeScript e CSS próprio responsivo; Node.js 24. |
| Painel web anterior | HTML, CSS e JavaScript (ES Modules); protótipo mantido em `admin_web/`, separado do portal completo. |
| API principal | Python 3.12, FastAPI, Pydantic, Uvicorn e Firebase Admin SDK. |
| Serviços complementares | Firebase Cloud Functions (JavaScript / Node.js 22), inclusive funcionalidades legadas e gatilhos. |
| Autenticação | Firebase Authentication, Google Sign-In e verificação de token no servidor. |
| Persistência | Cloud Firestore (NoSQL, baseado em documentos), com regras e índices versionados. |
| Imagens | Cloudinary para mídia de anúncios na API; Firebase Storage/Base64 em fluxos legados e armazenamento local em demonstração. Pillow e bibliotecas Flutter para preparação de imagens. |
| Chat | AES-256-GCM (biblioteca Cryptography em Python); acesso por HTTPS e autorização por participante. |
| Notificações e métricas | Firebase Cloud Messaging e Firebase Analytics, respeitando a configuração do ambiente. |
| Qualidade | Pytest, HTTPX, Node Test Runner, Flutter Test, Firebase Emulator e GitHub Actions. |
| Hospedagem | Configuração Render para API Python; Next.js compatível com Vercel; serviços Firebase e Cloudinary. |

As versões exatas e dependências são definidas em [pubspec.yaml](pubspec.yaml), [pubspec.lock](pubspec.lock), [requirements.txt](api_python/requirements.txt), [requirements-dev.txt](api_python/requirements-dev.txt) e nos arquivos `package.json` e de lock de cada módulo, quando disponíveis.

## Arquitetura do sistema

O Adota Fácil segue uma estrutura modular, separando apresentação, regras de negócio, acesso a dados e infraestrutura. O Flutter emprega uma organização inspirada em MVC, complementada por Repository, serviços, Provider e injeção de dependências.

```mermaid
flowchart LR
    A["Aplicativo Flutter"] --> B["API REST FastAPI"]
    C["Portal Next.js / administração"] --> B
    A --> D["Firebase Authentication"]
    C --> D
    B --> D
    B --> E["Cloud Firestore"]
    B --> F["Cloudinary"]
    B --> G["Firebase Cloud Messaging"]
    A -. "fluxos diretos e legados autorizados" .-> E
    C -. "perfil próprio, favoritos e denúncias" .-> E
    H["Cloud Functions / gatilhos legados"] --> E
```

### Organização do código e princípios SOLID

| Conceito | Aplicação no projeto |
| --- | --- |
| Model | Entidades como `PetModel` e `UsuarioModel`, conversão e representação dos dados. |
| View | Telas e widgets Flutter; componentes de apresentação no portal web. |
| Controller | Estado, ações e lógica de apresentação, com ChangeNotifier no Flutter. |
| Repository | Contratos e implementações para leitura e escrita de dados; adaptadores Firestore e API. |
| Service | Responsabilidades reutilizáveis, como autenticação, mídia, cache, relatórios e comunicação HTTP. |
| API | Rotas em `adota/main.py`, schemas, autorização, serviços de negócio e persistência distribuídos em módulos. |

Na refatoração Flutter, SRP separa responsabilidades (por exemplo, preparação de fotos); OCP e DIP favorecem substituição por interfaces e injeção de dependências; ISP divide contratos de leitura e escrita; LSP exige que adaptadores preservem comportamentos de autorização e visibilidade. Os testes verificam casos concretos desses contratos, sem constituir certificação integral de SOLID.

Para detalhes, consulte [Arquitetura](lib/docs/arquitetura.md), [SOLID — etapa 1](lib/docs/solid.md) e [SOLID — etapa 2](lib/docs/solid-v2.md).

### Modelo de dados (visão geral)

| Coleção ou domínio | Finalidade |
| --- | --- |
| `usuarios` | Perfis, tipo de usuário e informações necessárias às funcionalidades. |
| `animais` | Anúncios com dados do animal, fotos, tutor e situação da adoção. |
| `animaisArquivados` | Registros arquivados conforme as operações autorizadas. |
| `conversasAdocao` | Conversas e mensagens privadas, protegidas pela API e regras. |
| `avaliacoes`, `denuncias` | Reputação e moderação, conforme permissões. |
| `solicitacoesAdocao` | Coleção presente nas regras e fluxos de dados de adoção. |

As regras e os índices do Firestore ficam em [firestore.rules](firestore.rules) e [firestore.indexes.json](firestore.indexes.json). O código também mantém registros de mídia e auditoria. O acesso deve respeitar a titularidade, a finalidade de cada coleção e o fluxo de autorização.

## Estrutura do repositório

```text
adota/
├── lib/                    # Aplicativo Flutter
│   ├── controllers/        # Estado e lógica de apresentação
│   ├── models/             # Modelos e repositories
│   ├── services/           # Serviços e adaptadores
│   ├── view/               # Telas, widgets, temas e constantes
│   └── docs/               # Arquitetura e refatorações
├── assets/                 # Recursos visuais do aplicativo
├── android/                # Configuração Android e compilação
├── test/                   # Testes Flutter
├── api_python/
│   ├── adota/              # API FastAPI e regras de negócio
│   ├── tests/              # Testes Python
│   └── requirements*.txt   # Dependências
├── web_site/               # Portal Next.js e painel integrado
├── admin_web/              # Protótipo anterior do painel web
├── functions/              # Cloud Functions, testes e ferramentas
├── docs/                   # Documentação adicional
├── .github/workflows/      # Integração contínua e validações
├── firebase.json           # Firebase e emuladores
├── firestore.rules         # Regras do Firestore
├── firestore.indexes.json  # Índices do Firestore
├── storage.rules           # Regras de armazenamento
├── render.yaml             # Configuração da API no Render
├── CONTRIBUTING.md         # Guia de contribuição
└── README.md               # Este documento
```

O diretório `web_site/` é a evolução do protótipo `admin_web/`; não publique os dois como se fossem produtos independentes.

## Instalação e execução

### Pré-requisitos

Instale somente as ferramentas necessárias ao módulo que vai executar.

| Objetivo | Requisitos |
| --- | --- |
| Clonar e editar | Git, VS Code ou outro editor; acesso ao repositório. |
| API e testes Python | Python 3.12 e pip. |
| Portal/painel web | Node.js 24, npm. |
| Cloud Functions e emulação | Node.js 22, npm, Java 21 e acesso à rede para instalar dependências e emuladores. |
| Mobile Android | Flutter estável compatível com Dart 3.12.1, Android Studio/Android SDK e emulador Android; configuração verificada pelo `flutter doctor`. |

### Clonar o projeto

```powershell
git clone https://github.com/Adota-facil/adota.git
cd adota
```

A `main` é a versão principal. Para trabalhar com os testes ampliados, utilize a branch indicada no roteiro de testes. Não apague nem sobrescreva alterações locais de outros integrantes.

### Executar a API em demonstração isolada

Use o projeto fictício `demo-adota-facil`, com Auth e Firestore emulados. Não são necessárias credenciais administrativas reais.

1. Na raiz do repositório, crie e prepare o ambiente Python conforme a seção [Como executar os testes](#como-executar-os-testes), passo 2, e permaneça na raiz.
2. Em um primeiro terminal PowerShell, instale as dependências e inicie os emuladores (Node 22 e Java 21):

```powershell
npm.cmd --prefix functions install --ignore-scripts
& .\functions\node_modules\.bin\firebase.cmd emulators:start --project demo-adota-facil --config firebase.json --only auth,firestore
```

3. Em um segundo terminal, na raiz, inicie a API:

```powershell
$python = (Resolve-Path ".\.venv\Scripts\python.exe").Path
$env:ADOTA_FIREBASE_PROJECT = "demo-adota-facil"
$env:FIREBASE_AUTH_EMULATOR_HOST = "127.0.0.1:9099"
$env:FIRESTORE_EMULATOR_HOST = "127.0.0.1:8080"
$env:ADOTA_FCM = "0"
Remove-Item Env:ADOTA_VERIFICAR_CLOUDINARY, Env:ADOTA_DIAGNOSTICO_MIDIA, Env:ADOTA_SOMENTE_LEITURA -ErrorAction SilentlyContinue
& $python -m uvicorn adota.main:app --app-dir api_python --host 127.0.0.1 --port 8000
```

4. Abra [http://localhost:8000/docs](http://localhost:8000/docs) e confira [http://localhost:8000/health](http://localhost:8000/health). Encerre os processos com Ctrl+C.

Fotos fictícias são gravadas localmente em `media-demo` ou no caminho indicado por `ADOTA_MEDIA_DEMO`. O chat manual requer configuração de uma chave criptográfica exclusiva de demonstração; não reutilize a chave da hospedagem.

### Executar o aplicativo Flutter

Na raiz:

```powershell
flutter doctor
flutter pub get
flutter devices
```

Para demonstração **somente em emulador Android, modo debug**, mantenha os emuladores Firebase e a API Python local em execução. A configuração de demonstração precisa sobrescrever a configuração Android apenas para o build debug, sem modificar o arquivo de produção. Utilize a fixture existente:

```powershell
$debugConfig = "android/app/src/debug/google-services.json"
if (Test-Path $debugConfig) { throw "Já existe configuração debug. Confira-a antes de continuar." }
Copy-Item "functions/test-fixtures/google-services.demo.json" $debugConfig
flutter run --debug --dart-define=ADOTA_EMULADORES=true --dart-define=ADOTA_API_PYTHON=true
```

O Android Emulator acessa a máquina anfitriã pelo endereço `10.0.2.2:8000`. O código recusa o modo de demonstração se o projeto Firebase não for `demo-adota-facil`. Ao terminar a demonstração, remova somente o arquivo debug que você criou. Não versionar esse arquivo local. Nunca execute uma compilação normal para testar gravações em dados reais.

### Executar o portal web

Use Node.js 24. Na raiz do repositório:

```powershell
npm.cmd --prefix web_site ci --ignore-scripts
npm.cmd --prefix web_site run dev
```

Abra [http://localhost:3000](http://localhost:3000). Para verificar tipos e compilação:

```powershell
npm.cmd --prefix web_site run typecheck
npm.cmd --prefix web_site run build
```

**Atenção:** o portal e o protótipo administrativo usam a configuração remota definida em `web_site/lib/config.mjs` e `admin_web/public/config.mjs`. Estar em localhost **não** torna o Firebase nem a API locais. Use a interface somente para leitura/inspeção ou com autorização e contas de homologação; para testes automatizados, use os comandos isolados abaixo. Um portal totalmente emulado exigirá configuração específica de Firebase, origem HTTPS da API e CSP, que não está automatizada neste roteiro.

## API REST e Swagger

A API FastAPI oferece documentação interativa OpenAPI/Swagger:

| Endereço | Uso |
| --- | --- |
| [Swagger local](http://localhost:8000/docs) | Consultar e testar a API local do ambiente fictício. |
| [OpenAPI local](http://localhost:8000/openapi.json) | Contrato da API em JSON. |
| [Swagger da API de homologação configurada](https://adota-facil-api-homologacao.onrender.com/docs) | Consultar o contrato da API remota; a disponibilidade depende da hospedagem. |
| [Health da homologação](https://adota-facil-api-homologacao.onrender.com/health) | Verificação de disponibilidade. |

Principais grupos de rotas (a documentação OpenAPI gerada é a referência para a lista completa):

| Método e caminho | Finalidade |
| --- | --- |
| `GET /health` | Disponibilidade. |
| `GET /animais`, `GET /animais/{id_animal}` | Catálogo público e detalhe. |
| `GET /meus-animais` | Anúncios próprios, incluindo adotados, com autenticação. |
| `POST /animais`, `PUT /animais/{id_animal}` | Cadastro e edição de anúncio autenticados. |
| `PATCH /animais/{id_animal}/adocao`, `DELETE /animais/{id_animal}` | Alteração de adoção e arquivamento. |
| `GET /animais/{id_animal}/contato` | Contato do anunciante, com autenticação e verificações. |
| `GET /anunciantes/{uid}/avaliacoes` | Avaliações públicas do anunciante. |
| `/conversas`, `/conversas/{conversa}/mensagens` | Conversas e mensagens; acesso restrito aos participantes. |
| `POST /fotos`, `DELETE /fotos/{id_foto}` | Gerenciamento autorizado de fotos. |
| `POST /contas/excluir` | Exclusão da própria conta, com confirmação recente de identidade. |
| `GET /dashboard/resumo`, `/admin/...` | Indicadores, registros, moderação e gestão assistida com claim administrativa. |

Para testar uma rota de leitura protegida no Swagger, utilize o botão **Authorize** com um token de identidade Firebase de uma conta de demonstração/autorizada, sem o prefixo Bearer. A interface foi configurada para envios manuais apenas de GET, reduzindo o risco de gravações indevidas; o código da API mantém a autorização em todos os métodos. Nunca compartilhe tokens em relatórios ou capturas de tela.

## Configuração e variáveis de ambiente

As variáveis abaixo são utilizadas conforme o componente. Não copie valores de produção para testes.

| Nome | Finalidade |
| --- | --- |
| `ADOTA_FIREBASE_PROJECT` | Seleção do projeto; em testes locais, `demo-adota-facil`. |
| `FIREBASE_AUTH_EMULATOR_HOST`, `FIRESTORE_EMULATOR_HOST` | Endereços dos emuladores locais. |
| `GOOGLE_APPLICATION_CREDENTIALS` | Caminho privado da credencial administrativa em ambiente autorizado; não publicar o arquivo. |
| `CLOUDINARY_URL` | Credencial secreta para mídia na hospedagem. |
| `ADOTA_CHAT_KEY_V1` | Chave AES do chat; guardar exclusivamente em cofre de segredos. |
| `ADOTA_CORS_ORIGINS` | Origens HTTPS exatas autorizadas a acessar a API. |
| `ADOTA_SOMENTE_LEITURA` | Quando `1`, bloqueia métodos de escrita na API. |
| `ADOTA_FCM` | Habilita notificações de novos anúncios quando `1`. |
| `ADOTA_MEDIA_DEMO`, `ADOTA_DEMO_MEDIA_URL` | Pasta de mídia e endereço de fotos em demonstração. |
| `ADOTA_INTEGRACAO`, `ADOTA_CARGA_EMULADOR` | Habilitam os testes opcionais com emuladores locais. |
| `ADOTA_BACKUP_KEY` | Chave protegida para o procedimento administrativo de backup de mídia. |
| `ADOTA_EMULADORES`, `ADOTA_API_PYTHON`, `ADOTA_API_URL` | Opções de compilação Flutter passadas por `--dart-define`. |

O arquivo `render.yaml` registra a configuração de homologação do servidor utilizando Python 3.12, verificação `/health` e, no modelo versionado, modo somente leitura e FCM desativado. Confira as configurações reais da hospedagem antes de qualquer implantação.

## Como executar os testes

O procedimento abaixo é para **Windows, no PowerShell do VS Code**. Os testes automatizados não precisam do Swagger, de servidor iniciado, de APK instalado nem de credenciais de produção. A integração com Firebase Emulator é opcional e tem um procedimento próprio.

### 1. Atualizar o projeto

Abra a pasta do repositório no VS Code e um terminal PowerShell. Na raiz do projeto (onde ficam `api_python`, `functions` e `pubspec.yaml`), execute:

```powershell
git fetch origin
git switch test/ampliacao-qualidade
git pull --ff-only
```

Se ainda não tiver o projeto, clone-o com `git clone -b test/ampliacao-qualidade https://github.com/Adota-facil/adota.git` e entre na pasta `adota`. É preciso ter acesso ao repositório. Não descarte alterações locais se o Git impedir a troca de branch.

A branch acima contém os testes ampliados; após sua integração à `main`, utilize a branch principal atualizada.

### 2. Preparar o Python (uma vez por computador)

Instale o **Python 3.12** e confira a versão:

```powershell
py -3.12 --version
py -3.12 -m venv .venv
$python = (Resolve-Path ".\.venv\Scripts\python.exe").Path
& $python -m pip install -r api_python/requirements-dev.txt
& $python -m pip check
& $python -m pytest --version
```

Se o comando `py` não estiver disponível, confirme que `python --version` mostra Python 3.12 e use `python -m venv .venv`.

Se a pasta `.venv` já existir com Python 3.12, reutilize-a e execute os comandos a partir da definição de `$python`. Em um novo terminal, na raiz do projeto, defina `$python` novamente.

**Não precisa ativar o ambiente virtual nem executar `iniciar.bat`.** O comando `& $python` usa diretamente o Python do ambiente virtual, evitando os erros do `Activate.ps1`.

Antes dos testes, mantenha o projeto em modo de demonstração e desative opções de serviços externos:

```powershell
$env:ADOTA_FIREBASE_PROJECT = "demo-adota-facil"
Remove-Item Env:ADOTA_INTEGRACAO, Env:ADOTA_CARGA_EMULADOR, Env:ADOTA_SOMENTE_LEITURA, Env:ADOTA_VERIFICAR_CLOUDINARY, Env:ADOTA_DIAGNOSTICO_MIDIA, Env:ADOTA_FCM -ErrorAction SilentlyContinue
cd api_python
```

### 3. Testes de funcionalidade

Verificam catálogo, autenticação, permissões, cadastro, edição, adoção, arquivamento, chat, fotos, gestão administrativa e outros contratos da API.

Execute **dentro da pasta `api_python`**:

```powershell
& $python -m pytest -v --ignore=tests/test_carga.py --ignore=tests/test_carga_ampliada.py --ignore=tests/test_estrutural.py --ignore=tests/test_estrutural_ampliado.py --ignore=tests/test_documentacao.py
```

Critério: os comportamentos, respostas HTTP, dados e permissões devem corresponder ao esperado; ações não autorizadas devem ser recusadas.

### 4. Testes estruturais

```powershell
& $python -m pytest -v tests/test_estrutural.py tests/test_documentacao.py tests/test_estrutural_ampliado.py
```

Critério: rotas e identificadores OpenAPI únicos, autorização obrigatória nas rotas privadas e administrativas, contratos de resposta coerentes, ausência de ciclos entre camadas Python e bloqueio de gravações em modo somente leitura.

### 5. Testes de carga

```powershell
& $python -m pytest -v -s tests/test_carga.py tests/test_carga_ampliada.py
```

Executa 5.150 requisições sintéticas em nove lotes, com até 100 simultâneas, sem enviar tráfego ao servidor publicado.

Critérios: **zero respostas inesperadas e P95 de até 2.000 ms por lote**. Respostas HTTP 400, 401 e 403 são consideradas corretas quando previstas pelo cenário. O parâmetro `-s` mostra os indicadores de carga no terminal.

Para salvar a saída completa de um comando de teste, acrescente `| Tee-Object -FilePath resultado.txt` ao final da linha. Os tempos variam conforme o computador e não representam a capacidade da hospedagem em produção.

### 6. Executar todos os testes Python de uma vez

```powershell
& $python -m pytest -v -s
```

Como interpretar o resultado no terminal:

- `PASSED`: teste aprovado.
- `FAILED`: teste reprovado; consulte a mensagem de falha.
- `SKIPPED`: teste não executado (por exemplo, integração que exige Firebase Emulator).
- `WARNING`: aviso; não é reprovação por si só.

Ao concluir, volte para a raiz do repositório com `cd ..`.

### 7. Testes complementares do aplicativo, portal e painel

Execute a partir da **raiz do repositório**, com Node.js 24 para portal/painel e Flutter SDK estável instalado:

```powershell
# Portal web
npm.cmd --prefix web_site test

# Painel administrativo
node --test admin_web/tests/*.test.mjs

# Aplicativo Flutter
flutter pub get
flutter analyze --no-fatal-infos
flutter test
```

Para compilar os módulos Python sem iniciar o servidor:

```powershell
& $python -m compileall -q api_python/adota api_python/tests
```

### 8. Firebase Emulator e Cloud Functions (opcional)

Para a integração real em um **ambiente local isolado**, instale Node.js 22 e Java 21. Na raiz do projeto, instale as dependências e execute os testes unitários das Cloud Functions:

```powershell
npm.cmd --prefix functions install --ignore-scripts
npm.cmd --prefix functions test
```

Inicie os emuladores locais e execute os testes de regras:

```powershell
& .\functions\node_modules\.bin\firebase.cmd emulators:exec --project demo-adota-facil --config firebase.json --only auth,firestore,storage,functions "npm --prefix functions run test:rules"
```

Para executar também a integração Python e o teste opcional de carga do Firebase Emulator (80 consultas), ainda na raiz do projeto:

```powershell
$env:Path = "$(Split-Path $python);$env:Path"
$env:ADOTA_FIREBASE_PROJECT = "demo-adota-facil"
$env:ADOTA_INTEGRACAO = "1"
$env:ADOTA_CARGA_EMULADOR = "1"
$env:PYTHONPATH = "api_python"
& .\functions\node_modules\.bin\firebase.cmd emulators:exec --project demo-adota-facil --config firebase.json --only auth,firestore "python -m pytest -v -s api_python/tests/test_emulador.py api_python/tests/test_carga.py"
Remove-Item Env:ADOTA_INTEGRACAO, Env:ADOTA_CARGA_EMULADOR, Env:PYTHONPATH -ErrorAction SilentlyContinue
```

Use somente o projeto fictício `demo-adota-facil`. Nunca execute testes de carga na API publicada nem conecte os testes a bancos, contas, fotos ou credenciais reais.

## Evidências da última validação registrada

Em 16/12/2026, os testes ampliados foram executados localmente sobre a base `605e8d4` (commit inicial da ampliação `3ee8b6a`), e as validações do GitHub Actions da versão principal foram consultadas.

| Categoria | Casos aprovados |
| --- | ---: |
| Funcionalidade (API, portal, painel, mobile e integração) | 228 |
| Estrutural (Pytest) | 38 |
| Carga (Pytest) | 6 |
| **Total dos conjuntos distintos** | **272** |

Nenhuma reprovação nessas execuções. A suíte Python completa local registrou 122 aprovados e 9 ignorados (8 integrações comprovadas separadamente no CI da versão principal e 1 carga opcional do emulador não executada). O teste de carga local verificou 5.150 requisições, com até 100 simultâneas e nenhum resultado inesperado. Os números agregam diferentes conjuntos e ambientes; são um registro histórico da validação, não uma garantia de que futuras versões terão os mesmos resultados.

[Consultar a execução da versão principal no GitHub Actions](https://github.com/Adota-facil/adota/actions/runs/49929944046).

## Onde ficam os testes?

| Categoria | Arquivos |
| --- | --- |
| Funcionalidade | `api_python/tests/test_funcionalidade.py`, `test_funcionalidade_ampliada.py` e demais testes funcionais da API |
| Estrutural | `api_python/tests/test_estrutural.py`, `test_estrutural_ampliado.py` e `test_documentacao.py` |
| Carga | `api_python/tests/test_carga.py` e `test_carga_ampliada.py` |
| Integração Firebase | `api_python/tests/test_emulador.py` e `functions/test-rules/` |
| Portal e painel | `web_site/tests/` e `admin_web/tests/` |
| Mobile | `test/` |
| Cloud Functions | `functions/*.test.js` |

## Automação dos testes

O GitHub Actions executa os testes nos workflows [Testes de qualidade](.github/workflows/testes-qualidade.yml) e [Validação do Adota Fácil](.github/workflows/validacao-refatoracao.yml). Na primeira opção, a execução manual permite marcar `emulador` para incluir os testes de integração e carga local com Firebase.

Consulte também o [documento técnico de testes de qualidade](docs/testes-qualidade.md) para mais detalhes, critérios e limites de cada modalidade.

O Swagger é usado para consultar o contrato da API e realizar testes manuais das rotas. Ele não é necessário para executar o Pytest.

## Segurança e privacidade

- O cliente usa Firebase Authentication; a API verifica o token de identidade no servidor, inclusive bloqueio de conta e claim booleana `admin=true` em rotas administrativas.
- As consultas públicas e os perfis públicos devem excluir informações privadas desnecessárias. Animais adotados não são devolvidos no catálogo público.
- Perfis e dados privados só devem ser acessados conforme titularidade e permissões. As regras do Firestore limitam os acessos diretos dos clientes.
- O conteúdo textual do chat é cifrado com AES-256-GCM, nonce aleatório e autenticação do contexto; somente os participantes têm acesso pela API. **Não se trata de criptografia ponta a ponta**: o servidor que possui a chave pode decifrar. Metadados necessários permanecem armazenados.
- A retenção de 365 dias a partir da última atividade é uma proposta documentada; ainda não há exclusão automática por idade. A política de privacidade e a gestão de chaves e backups devem ser aprovadas antes da publicação.
- As ações administrativas assistidas exigem autorização, justificativa e auditoria, preservando titularidade e evitando registro desnecessário de conteúdo pessoal.
- A exclusão de conta e a migração de fotos seguem procedimentos próprios de validação, preservação de backup e revisão de registros legados.
- Nunca versionar credenciais Firebase Admin, senhas, tokens, chave do chat, chaves de assinatura Android, backups privados, ambientes virtuais `.venv` ou dados reais. Não incluir informações pessoais em arquivos de teste, prints ou logs.
- CORS, HTTPS, regras de segurança, permissões IAM e cabeçalhos do portal devem ser verificados durante a homologação.

Relate suspeitas de falhas de segurança diretamente aos responsáveis pelo projeto, em canal privado, com evidência fictícia ou anonimizada. Não publique vulnerabilidades acompanhadas de dados ou segredos.

A documentação e os controles técnicos não equivalem a uma certificação de conformidade legal ou auditoria integral de segurança.

## Publicação e distribuição

| Componente | Configuração / procedimento |
| --- | --- |
| API Python | Render: diretório raiz `api_python`; build `pip install -r requirements.txt`; start `uvicorn adota.main:app --host 0.0.0.0 --port $PORT`; health check `/health`. |
| Portal web | Next.js em hospedagem compatível (Vercel, conforme roteiro técnico), raiz `web_site`, Node 24. |
| Firebase | Cloud Firestore, Authentication, índices, regras e Functions no projeto autorizado. |
| Cloudinary | Mídia de anúncios, credencial configurada somente no servidor. |
| Android | Artefatos produzidos pelos scripts de compilação e assinatura, depois da homologação. |

O `render.yaml` contém um modelo de serviço de homologação com deploy automático desabilitado. Para publicar alterações, confira o projeto, a branch, variáveis e saúde do serviço; atualize as origens CORS e domínios autorizados do Firebase somente quando necessário. Coordene alterações de regras, índices, gatilhos e versões do app para evitar incompatibilidades.

Scripts Android existentes:

- [gerar_apk_homologacao.ps1](api_python/gerar_apk_homologacao.ps1) — APK de teste para dispositivo físico, com URL HTTPS da API e verificações de saúde/configuração.
- [gerar_apk_release.ps1](api_python/gerar_apk_release.ps1) — APK release, exige keystore e senhas protegidas, verifica assinatura e gera SHA-256.

Não gere nem distribua novo APK de produção, altere regras de produção, habilite gravações/notificações ou contrate serviços pagos sem aprovação da equipe. A existência dos scripts não significa que a versão foi distribuída.

## Contribuição e manutenção

Consulte [CONTRIBUTING.md](CONTRIBUTING.md). Fluxo recomendado:

1. Atualize a `main` e crie uma branch exclusiva para a alteração (`feature/`, `fix/`, `test/` ou `docs/`).
2. Mantenha separação de responsabilidades, padrões do módulo e compatibilidade de funcionalidades.
3. Teste com dados fictícios e execute as suítes relevantes e as análises estáticas.
4. Faça commits pequenos, com mensagens descritivas.
5. Abra Pull Request com descrição, evidências dos testes, mudanças de configuração e limitações conhecidas.
6. Aguarde revisão e aprovação da equipe antes de integrar à `main` e publicar.

Em um incidente, suspenda alterações, preserve dados e logs sem segredos, identifique a versão e reproduza em ambiente isolado. Reversão, restauração e operações em dados reais exigem autorização e backup verificado.

## Limitações e próximas etapas

- Testes automatizados demonstram os cenários exercitados; não comprovam ausência de todos os bugs nem cobertura integral de código.
- A carga simulada local (5.150 requisições e até 100 simultâneas) não mede a infraestrutura remota. Carga em produção e testes prolongados exigem ambiente dedicado e autorização; a carga opcional do emulador deve ser executada separadamente.
- Homologar em aparelhos Android físicos e navegadores reais: login Google, upload de fotos, chat, moderação, CORS, CSP, notificações e transições.
- Verificar as permissões mínimas de gestão assistida, as regras e os índices em ambiente de teste antes de liberar operações.
- O portal efetua pesquisa/ordenação nas páginas carregadas; a sessão web fica em memória e recarregar pode exigir novo login. Relatórios web CSV/impressão não são geração nativa de XLSX/PDF.
- Validar políticas de privacidade, termos de uso, canais de contato e responsabilidades antes da liberação pública. Não há certificação automática de LGPD.
- A disponibilização de APK depende de compilação, assinatura e aprovação da distribuição.

## Documentação técnica

| Documento | Conteúdo |
| --- | --- |
| [API Python](api_python/README.md) | Execução emulada, implantação, mídia, chat e políticas técnicas. |
| [Portal Next.js](web_site/README.md) | Instalação, verificação, restrições e publicação. |
| [Painel administrativo anterior](admin_web/README.md) | Funcionalidades e validação do protótipo. |
| [Arquitetura](lib/docs/arquitetura.md) | Padrões, estrutura de dados e decisões técnicas. |
| [Adequações SOLID](lib/docs/solid.md) / [segunda etapa](lib/docs/solid-v2.md) | Refatorações, responsabilidades e contratos. |
| [Gestão assistida](docs/gestao-assistida.md) | Regras, permissões e auditoria administrativa. |
| [Fluidez de navegação](docs/fluidez-navegacao.md) | Estratégias de desempenho e testes. |
| [Testes de qualidade](docs/testes-qualidade.md) | Cenários, comandos e critérios de aprovação. |
| [Contribuição](CONTRIBUTING.md) | Fluxo de desenvolvimento e revisão. |

## Equipe e licença

Projeto acadêmico desenvolvido coletivamente no contexto do Projeto Integrador de Desenvolvimento de Sistemas. O histórico de commits e os [contribuidores do repositório](https://github.com/Adota-facil/adota/graphs/contributors) registram as contribuições no código. A identificação oficial dos integrantes e da orientação acadêmica deve ser mantida pela equipe.

Não foi identificado um arquivo `LICENSE` nesta versão do repositório. Portanto, não se presume licença de código aberto ou autorização de distribuição. A definição de licença, créditos oficiais e canal de contato deve ser aprovada pela equipe e pelos responsáveis.

