# Adota Fácil

Plataforma de adoção de animais composta pelo aplicativo Flutter, API Python (FastAPI), portal web, painel administrativo e serviços Firebase.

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

## Automação e documentação

O GitHub Actions executa os testes nos workflows [Testes de qualidade](.github/workflows/testes-qualidade.yml) e [Validação do Adota Fácil](.github/workflows/validacao-refatoracao.yml). Na primeira opção, a execução manual permite marcar `emulador` para incluir os testes de integração e carga local com Firebase.

Consulte também o [documento técnico de testes de qualidade](docs/testes-qualidade.md) para mais detalhes, critérios e limites de cada modalidade.

O Swagger é usado para consultar o contrato da API e realizar testes manuais das rotas. Ele não é necessário para executar o Pytest.
